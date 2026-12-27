import { FieldValue } from "firebase-admin/firestore";
import { onCall } from "firebase-functions/v2/https";
import { db } from "./admin";
import { REGION } from "./config";
import { fail } from "./errors";
import { unshareLists } from "./lists";
import { ownProfile } from "./photos";
import {
  auditData,
  auditRef,
  cleanRoomName,
  memberData,
  memberRef,
  membershipRef,
  requireMemberUid,
  requireRoomId,
  requireUid,
  roomRef,
  roomsCollection,
} from "./refs";

const options = { region: REGION };

export const createRoom = onCall(options, async (request) => {
  const uid = requireUid(request);
  const name = cleanRoomName(request.data?.name);
  const profile = await ownProfile(uid, request);

  const room = roomsCollection().doc();
  const now = FieldValue.serverTimestamp();
  const batch = db.batch();
  batch.set(room, {
    name,
    hostUid: uid,
    status: "active",
    memberCount: 1,
    createdAt: now,
    updatedAt: now,
  });
  batch.set(memberRef(room.id, uid), memberData(uid, "host", profile));
  batch.set(membershipRef(uid, room.id), {
    roomId: room.id,
    name,
    role: "host",
    joinedAt: now,
  });
  batch.set(auditRef(room.id), auditData("room_created", uid, uid));
  await batch.commit();

  return { roomId: room.id };
});

export const leaveRoom = onCall(options, async (request) => {
  const uid = requireUid(request);
  const roomId = requireRoomId(request.data?.roomId);

  await db.runTransaction(async (tx) => {
    const [roomSnap, memberSnap] = await Promise.all([
      tx.get(roomRef(roomId)),
      tx.get(memberRef(roomId, uid)),
    ]);
    if (!roomSnap.exists) throw fail("ROOM_NOT_FOUND", "This room no longer exists.");
    if (memberSnap.data()?.status !== "active") {
      throw fail("PERMISSION_DENIED", "You are not a member of this room.");
    }

    const room = roomSnap.data()!;
    const now = FieldValue.serverTimestamp();
    if (memberSnap.data()!.role === "host") {
      if (room.memberCount > 1) {
        throw fail("HOST_TRANSFER_REQUIRED", "Choose a new host before leaving the room.");
      }
      tx.update(roomRef(roomId), { status: "archived", memberCount: 0, updatedAt: now });
    } else {
      tx.update(roomRef(roomId), { memberCount: FieldValue.increment(-1), updatedAt: now });
    }
    tx.update(memberRef(roomId, uid), { status: "left", leftAt: now });
    tx.delete(membershipRef(uid, roomId));
    tx.set(auditRef(roomId), auditData("member_left", uid, uid));
  });
  await unshareLists(roomId, uid);

  return { ok: true };
});

export const removeRoomMember = onCall(options, async (request) => {
  const uid = requireUid(request);
  const roomId = requireRoomId(request.data?.roomId);
  const targetUid = requireMemberUid(request.data?.memberUid);

  await db.runTransaction(async (tx) => {
    const [roomSnap, targetSnap] = await Promise.all([
      tx.get(roomRef(roomId)),
      tx.get(memberRef(roomId, targetUid)),
    ]);
    if (!roomSnap.exists) throw fail("ROOM_NOT_FOUND", "This room no longer exists.");
    const room = roomSnap.data()!;
    if (room.status !== "active" || room.hostUid !== uid) {
      throw fail("PERMISSION_DENIED", "Only the host can remove members.");
    }
    if (targetUid === uid) {
      throw fail("HOST_ACTION_REQUIRED", "The host cannot be removed. Transfer hosting first.");
    }
    if (targetSnap.data()?.status !== "active") {
      throw fail("INVALID_ARGUMENT", "That person is not an active member.");
    }

    const now = FieldValue.serverTimestamp();
    tx.update(memberRef(roomId, targetUid), {
      status: "removed",
      removedAt: now,
      removedBy: uid,
    });
    tx.update(roomRef(roomId), { memberCount: FieldValue.increment(-1), updatedAt: now });
    tx.delete(membershipRef(targetUid, roomId));
    tx.set(auditRef(roomId), auditData("member_removed", uid, targetUid));
  });
  await unshareLists(roomId, targetUid);

  return { ok: true };
});

export const transferHost = onCall(options, async (request) => {
  const uid = requireUid(request);
  const roomId = requireRoomId(request.data?.roomId);
  const newHostUid = requireMemberUid(request.data?.newHostUid);

  await db.runTransaction(async (tx) => {
    const [roomSnap, targetSnap] = await Promise.all([
      tx.get(roomRef(roomId)),
      tx.get(memberRef(roomId, newHostUid)),
    ]);
    if (!roomSnap.exists) throw fail("ROOM_NOT_FOUND", "This room no longer exists.");
    const room = roomSnap.data()!;
    if (room.status !== "active" || room.hostUid !== uid) {
      throw fail("PERMISSION_DENIED", "Only the host can transfer hosting.");
    }
    if (newHostUid === uid || targetSnap.data()?.status !== "active") {
      throw fail("INVALID_ARGUMENT", "Choose another active member.");
    }

    const now = FieldValue.serverTimestamp();
    tx.update(roomRef(roomId), { hostUid: newHostUid, updatedAt: now });
    tx.update(memberRef(roomId, uid), { role: "member" });
    tx.update(memberRef(roomId, newHostUid), { role: "host" });
    tx.set(membershipRef(uid, roomId), { role: "member" }, { merge: true });
    tx.set(membershipRef(newHostUid, roomId), { role: "host" }, { merge: true });
    tx.set(auditRef(roomId), auditData("host_transferred", uid, newHostUid));
  });

  return { ok: true };
});
