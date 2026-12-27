import { FieldValue } from "firebase-admin/firestore";
import { CallableRequest, onCall } from "firebase-functions/v2/https";
import { db } from "./admin";
import { REGION } from "./config";
import { fail } from "./errors";
import {
  auditData,
  auditRef,
  memberRef,
  membershipRef,
  profileOf,
  requireRoomId,
  requireUid,
  roomRef,
} from "./refs";

const options = { region: REGION };

/** A 256 pixel JPEG is about 20 KB; this leaves room for PNG. */
const PHOTO_MAX = 200_000;
const PHOTO = /^data:image\/(jpeg|png);base64,[A-Za-z0-9+/]+={0,2}$/;

export const photoRef = (uid: string) =>
  db.collection("users").doc(uid).collection("profile").doc("photo");

/** Name and picture to show in a room: the uploaded one, else the sign-in one. */
export async function ownProfile(uid: string, request: CallableRequest) {
  const profile = profileOf(request);
  const photo = (await photoRef(uid).get()).data()?.photo as string | undefined;
  return { ...profile, photoUrl: photo ?? profile.photoUrl };
}

/** A data URL of a small picture, or null to remove it. */
function requirePhoto(value: unknown): string | null {
  if (value === null) return null;
  if (typeof value !== "string" || value.length > PHOTO_MAX || !PHOTO.test(value)) {
    throw fail("INVALID_ARGUMENT", "Choose a smaller JPEG or PNG photo.");
  }
  // The content must be the picture it says it is.
  const [header, body] = value.split(",", 2);
  const start = Buffer.from(body.slice(0, 12), "base64").toString("hex");
  const expected = header.includes("jpeg") ? "ffd8ff" : "89504e47";
  if (!start.startsWith(expected)) throw fail("INVALID_ARGUMENT", "That is not a photo.");
  return value;
}

export const setProfilePhoto = onCall(options, async (request) => {
  const uid = requireUid(request);
  const photo = requirePhoto(request.data?.photo);

  const memberships = await db.collection("users").doc(uid).collection("roomMemberships").get();
  const batch = db.batch();
  if (photo) batch.set(photoRef(uid), { photo, updatedAt: FieldValue.serverTimestamp() });
  else batch.delete(photoRef(uid));
  // Rooms show a copy; without an own photo, the sign-in one comes back.
  for (const room of memberships.docs) {
    batch.set(
      memberRef(room.id, uid),
      { photoUrl: photo ?? profileOf(request).photoUrl },
      { merge: true },
    );
  }
  await batch.commit();
  return { ok: true };
});

export const setRoomPhoto = onCall(options, async (request) => {
  const uid = requireUid(request);
  const roomId = requireRoomId(request.data?.roomId);
  const photo = requirePhoto(request.data?.photo);

  await db.runTransaction(async (tx) => {
    const [room, member, active] = await Promise.all([
      tx.get(roomRef(roomId)),
      tx.get(memberRef(roomId, uid)),
      tx.get(roomRef(roomId).collection("members").where("status", "==", "active")),
    ]);
    if (!room.exists || room.data()!.status !== "active") {
      throw fail("ROOM_NOT_FOUND", "This room no longer exists.");
    }
    if (member.data()?.status !== "active") {
      throw fail("PERMISSION_DENIED", "You are not a member of this room.");
    }
    tx.update(roomRef(roomId), { photoUrl: photo, updatedAt: FieldValue.serverTimestamp() });
    // The room list is read from each member's own index.
    for (const m of active.docs) {
      tx.set(membershipRef(m.id, roomId), { photoUrl: photo }, { merge: true });
    }
    tx.set(auditRef(roomId), auditData("room_photo_changed", uid, uid));
  });
  return { ok: true };
});
