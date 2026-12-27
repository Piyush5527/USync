import { getAuth } from "firebase-admin/auth";
import {
  FieldValue,
  Query,
  QueryDocumentSnapshot,
  Timestamp,
  WriteBatch,
} from "firebase-admin/firestore";
import { onCall } from "firebase-functions/v2/https";
import { db } from "./admin";
import { REGION } from "./config";
import { forgetListMember, lists, unshareLists } from "./lists";
import {
  auditData,
  auditRef,
  memberRef,
  membershipRef,
  requireUid,
  roomRef,
  roomsCollection,
} from "./refs";

const PAGE = 300;

/** Applies `change` to every match. Each change must stop the document matching. */
async function forEveryMatch(
  query: Query,
  change: (batch: WriteBatch, doc: QueryDocumentSnapshot) => void,
): Promise<void> {
  for (;;) {
    const page = await query.limit(PAGE).get();
    if (page.empty) return;
    const batch = db.batch();
    page.docs.forEach((doc) => change(batch, doc));
    await batch.commit();
  }
}

/** A room nobody else is in goes completely, with its invitation codes. */
async function deleteRoom(roomId: string): Promise<void> {
  await unshareLists(roomId);
  await forEveryMatch(
    db.collection("inviteCodes").where("roomId", "==", roomId),
    (batch, doc) => batch.delete(doc.ref),
  );
  await db.recursiveDelete(roomRef(roomId));
}

/** Leaves one room, handing hosting to whoever has been there longest. */
async function leaveForGood(roomId: string, uid: string): Promise<void> {
  const nobodyLeft = await db.runTransaction(async (tx) => {
    const [room, member, active] = await Promise.all([
      tx.get(roomRef(roomId)),
      tx.get(memberRef(roomId, uid)),
      tx.get(roomRef(roomId).collection("members").where("status", "==", "active")),
    ]);
    if (!room.exists || member.data()?.status !== "active") {
      tx.delete(membershipRef(uid, roomId));
      return false;
    }

    const joined = (d: QueryDocumentSnapshot) =>
      (d.data().joinedAt as Timestamp | null)?.toMillis() ?? 0;
    const others = active.docs
      .filter((d) => d.id !== uid)
      .sort((a, b) => joined(a) - joined(b));
    const now = FieldValue.serverTimestamp();
    if (others.length === 0) {
      // Closed first, so nobody can join while it is being deleted.
      tx.update(roomRef(roomId), { status: "archived", memberCount: 0, updatedAt: now });
      return true;
    }

    if (member.data()!.role === "host") {
      const next = others[0].id;
      tx.update(roomRef(roomId), { hostUid: next, updatedAt: now });
      tx.update(memberRef(roomId, next), { role: "host" });
      tx.set(membershipRef(next, roomId), { role: "host" }, { merge: true });
      tx.set(auditRef(roomId), auditData("host_transferred", uid, next));
    }
    tx.update(roomRef(roomId), { memberCount: FieldValue.increment(-1), updatedAt: now });
    tx.delete(memberRef(roomId, uid));
    tx.delete(membershipRef(uid, roomId));
    tx.set(auditRef(roomId), auditData("member_left", uid, uid));
    return false;
  });

  if (nobodyLeft) {
    await deleteRoom(roomId);
    return;
  }
  await unshareLists(roomId, uid);
  await forgetListMember(roomId, uid);
  // Codes they made stop working.
  const invites = await roomRef(roomId).collection("invites").where("createdBy", "==", uid).get();
  await Promise.all(
    invites.docs
      .filter((d) => !d.data().revokedAt)
      .map((d) => d.ref.update({ revokedAt: FieldValue.serverTimestamp() })),
  );
}

/**
 * Deletes the caller's account and data. Safe to run again if it stops part
 * way: the sign-in is removed last.
 */
export const deleteAccount = onCall(
  { region: REGION, timeoutSeconds: 540 },
  async (request) => {
    const uid = requireUid(request);
    const user = db.collection("users").doc(uid);

    const memberships = await user.collection("roomMemberships").get();
    for (const room of memberships.docs) await leaveForGood(room.id, uid);
    // Rooms closed earlier, when they were the last one in them.
    const closed = await roomsCollection().where("hostUid", "==", uid).get();
    for (const room of closed.docs) await deleteRoom(room.id);

    // Their to-do lists, and items they added to other people's.
    const owned = await lists().where("ownerUid", "==", uid).get();
    for (const list of owned.docs) await db.recursiveDelete(list.ref);
    await forEveryMatch(
      db.collectionGroup("items").where("createdBy", "==", uid),
      (batch, doc) => batch.delete(doc.ref),
    );

    // Their messages, in every room they were ever in.
    await forEveryMatch(
      db.collectionGroup("messages").where("senderUid", "==", uid),
      (batch, doc) => batch.delete(doc.ref),
    );
    // Other people's messages stop listing them as a reader.
    await forEveryMatch(
      db.collectionGroup("messages").where("participantUids", "array-contains", uid),
      (batch, doc) =>
        batch.update(doc.ref, {
          participantUids: FieldValue.arrayRemove(uid),
          recipientUids: FieldValue.arrayRemove(uid),
          [`readBy.${uid}`]: FieldValue.delete(),
        }),
    );
    // Name and photo left behind in rooms.
    await forEveryMatch(
      db.collectionGroup("members").where("uid", "==", uid),
      (batch, doc) => batch.delete(doc.ref),
    );

    await db.collection("rateLimits").doc(uid).delete();
    await db.collection("rateLimits").doc(`message_${uid}`).delete();
    // Profile, events and device tokens.
    await db.recursiveDelete(user);
    await getAuth().deleteUser(uid);
    return { ok: true };
  },
);
