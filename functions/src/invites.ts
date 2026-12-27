import { DocumentSnapshot, FieldValue, Timestamp } from "firebase-admin/firestore";
import { CallableRequest, onCall } from "firebase-functions/v2/https";
import { db } from "./admin";
import { INVITE_TTL_MS, MAX_ROOM_MEMBERS, REGION } from "./config";
import { errorCodeOf, fail } from "./errors";
import { ownProfile } from "./photos";
import { assertInviteAttemptsAllowed, recordInviteFailure } from "./rateLimit";
import {
  auditData,
  auditRef,
  inviteRef,
  memberData,
  memberRef,
  membershipRef,
  requireInviteId,
  requireRoomId,
  requireUid,
  roomRef,
} from "./refs";
import { hashCode, newCode, parseCode } from "./tokens";

const options = { region: REGION };

const codeRef = (codeHash: string) => db.collection("inviteCodes").doc(codeHash);

async function requireHost(roomId: string, uid: string): Promise<void> {
  const snap = await roomRef(roomId).get();
  if (!snap.exists) throw fail("ROOM_NOT_FOUND", "This room no longer exists.");
  const room = snap.data()!;
  if (room.status !== "active" || room.hostUid !== uid) {
    throw fail("PERMISSION_DENIED", "Only the host can manage invitations.");
  }
}

export const createInvite = onCall(options, async (request) => {
  const uid = requireUid(request);
  const roomId = requireRoomId(request.data?.roomId);
  await requireHost(roomId, uid);

  const invite = roomRef(roomId).collection("invites").doc();
  const code = newCode();
  const expiresAt = Timestamp.fromMillis(Date.now() + INVITE_TTL_MS);
  const batch = db.batch();
  // `create` fails in the unlikely case the code is already taken.
  batch.create(codeRef(hashCode(code)), { roomId, inviteId: invite.id, expiresAt });
  batch.set(invite, {
    createdBy: uid,
    createdAt: FieldValue.serverTimestamp(),
    expiresAt,
    maxUses: null,
    useCount: 0,
    revokedAt: null,
  });
  await batch.commit();

  // The code is returned once and never stored.
  return { inviteId: invite.id, token: code, expiresAtMillis: expiresAt.toMillis() };
});

export const revokeInvite = onCall(options, async (request) => {
  const uid = requireUid(request);
  const roomId = requireRoomId(request.data?.roomId);
  const inviteId = requireInviteId(request.data?.inviteId);
  await requireHost(roomId, uid);

  const ref = inviteRef(roomId, inviteId);
  const snap = await ref.get();
  if (!snap.exists) throw fail("INVITE_INVALID", "This invitation does not exist.");
  if (!snap.data()!.revokedAt) await ref.update({ revokedAt: FieldValue.serverTimestamp() });
  return { ok: true };
});

const INVITE_FAILURES = new Set(["INVITE_INVALID", "INVITE_EXPIRED", "INVITE_REVOKED"]);

/** Applies the failed-attempt limit around any token check. */
async function guarded<T>(request: CallableRequest, run: (uid: string) => Promise<T>): Promise<T> {
  const uid = requireUid(request);
  await assertInviteAttemptsAllowed(uid);
  try {
    return await run(uid);
  } catch (error) {
    const code = errorCodeOf(error);
    if (code && INVITE_FAILURES.has(code)) await recordInviteFailure(uid);
    throw error;
  }
}

function checkInvite(room: DocumentSnapshot, invite: DocumentSnapshot): void {
  if (!room.exists || !invite.exists) {
    throw fail("INVITE_INVALID", "This invitation is not valid.");
  }
  const data = invite.data()!;
  if (data.revokedAt) throw fail("INVITE_REVOKED", "This invitation was cancelled by the host.");
  if ((data.expiresAt as Timestamp).toMillis() <= Date.now()) {
    throw fail("INVITE_EXPIRED", "This invitation has expired.");
  }
  if (room.data()!.status !== "active") {
    throw fail("INVITE_INVALID", "This invitation is not valid.");
  }
}

/** The room and invite a typed code stands for. */
async function lookUp(value: unknown): Promise<{ roomId: string; inviteId: string }> {
  const code = parseCode(value);
  const found = code ? (await codeRef(hashCode(code)).get()).data() : undefined;
  if (!found) throw fail("INVITE_INVALID", "This invitation is not valid.");
  return { roomId: found.roomId as string, inviteId: found.inviteId as string };
}

export const previewInvite = onCall(options, (request) =>
  guarded(request, async (uid) => {
    const parsed = await lookUp(request.data?.token);
    const [roomSnap, inviteSnap, memberSnap] = await Promise.all([
      roomRef(parsed.roomId).get(),
      inviteRef(parsed.roomId, parsed.inviteId).get(),
      memberRef(parsed.roomId, uid).get(),
    ]);
    checkInvite(roomSnap, inviteSnap);

    const room = roomSnap.data()!;
    const hostSnap = await memberRef(parsed.roomId, room.hostUid as string).get();
    return {
      roomId: parsed.roomId,
      roomName: room.name as string,
      hostName: (hostSnap.data()?.displayName as string | undefined) ?? "",
      memberCount: room.memberCount as number,
      maxMembers: MAX_ROOM_MEMBERS,
      isFull: (room.memberCount as number) >= MAX_ROOM_MEMBERS,
      alreadyMember: memberSnap.data()?.status === "active",
    };
  }),
);

export const joinRoom = onCall(options, (request) =>
  guarded(request, async (uid) => {
    const parsed = await lookUp(request.data?.token);
    const profile = await ownProfile(uid, request);
    const { roomId, inviteId } = parsed;

    // One transaction: capacity, invitation and membership change together.
    await db.runTransaction(async (tx) => {
      const [roomSnap, inviteSnap, memberSnap] = await Promise.all([
        tx.get(roomRef(roomId)),
        tx.get(inviteRef(roomId, inviteId)),
        tx.get(memberRef(roomId, uid)),
      ]);
      checkInvite(roomSnap, inviteSnap);

      const previous = memberSnap.data();
      if (previous?.status === "active") {
        throw fail("ALREADY_MEMBER", "You are already in this room.");
      }
      // A removed person needs an invitation created after their removal.
      if (previous?.status === "removed") {
        const removedAt = (previous.removedAt as Timestamp | null)?.toMillis() ?? 0;
        const createdAt = (inviteSnap.data()!.createdAt as Timestamp).toMillis();
        if (createdAt <= removedAt) {
          throw fail("INVITE_INVALID", "This invitation is not valid.");
        }
      }

      const room = roomSnap.data()!;
      if ((room.memberCount as number) >= MAX_ROOM_MEMBERS) {
        throw fail("ROOM_FULL", `This room already has ${MAX_ROOM_MEMBERS} members.`);
      }

      const now = FieldValue.serverTimestamp();
      tx.set(memberRef(roomId, uid), memberData(uid, "member", profile));
      tx.update(roomRef(roomId), { memberCount: FieldValue.increment(1), updatedAt: now });
      tx.update(inviteRef(roomId, inviteId), { useCount: FieldValue.increment(1) });
      tx.set(membershipRef(uid, roomId), {
        roomId,
        name: room.name,
        photoUrl: room.photoUrl ?? null,
        role: "member",
        joinedAt: now,
      });
      tx.set(auditRef(roomId), auditData("member_joined", uid, uid));
    });

    return { roomId };
  }),
);
