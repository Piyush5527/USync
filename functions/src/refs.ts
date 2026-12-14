import { FieldValue } from "firebase-admin/firestore";
import { CallableRequest } from "firebase-functions/v2/https";
import { db } from "./admin";
import { ROOM_NAME_MAX } from "./config";
import { fail } from "./errors";

export const roomsCollection = () => db.collection("rooms");

export const roomRef = (roomId: string) => roomsCollection().doc(roomId);

export const memberRef = (roomId: string, uid: string) =>
  roomRef(roomId).collection("members").doc(uid);

export const inviteRef = (roomId: string, inviteId: string) =>
  roomRef(roomId).collection("invites").doc(inviteId);

export const auditRef = (roomId: string) => roomRef(roomId).collection("audit").doc();

/** Per-user index of active rooms, so the app can list them with one query. */
export const membershipRef = (uid: string, roomId: string) =>
  db.collection("users").doc(uid).collection("roomMemberships").doc(roomId);

const DOC_ID = /^[A-Za-z0-9]{20}$/;
const UID = /^[A-Za-z0-9]{1,128}$/;

export function requireUid(request: CallableRequest): string {
  const uid = request.auth?.uid;
  if (!uid) throw fail("UNAUTHENTICATED", "Sign in to continue.");
  return uid;
}

export function requireRoomId(value: unknown): string {
  if (typeof value !== "string" || !DOC_ID.test(value)) {
    throw fail("INVALID_ARGUMENT", "Invalid room.");
  }
  return value;
}

export function requireInviteId(value: unknown): string {
  if (typeof value !== "string" || !DOC_ID.test(value)) {
    throw fail("INVALID_ARGUMENT", "Invalid invitation.");
  }
  return value;
}

export function requireMemberUid(value: unknown): string {
  if (typeof value !== "string" || !UID.test(value)) {
    throw fail("INVALID_ARGUMENT", "Invalid member.");
  }
  return value;
}

export function cleanRoomName(value: unknown): string {
  const name = typeof value === "string" ? value.trim() : "";
  if (name.length === 0 || name.length > ROOM_NAME_MAX) {
    throw fail("INVALID_ARGUMENT", `Room name must be 1-${ROOM_NAME_MAX} characters.`);
  }
  return name;
}

/** Name and photo only; emails are never copied into room data. */
export function profileOf(request: CallableRequest): { displayName: string; photoUrl: string | null } {
  const token = request.auth?.token;
  const name = typeof token?.name === "string" && token.name.trim() ? token.name.trim() : "Member";
  const picture = typeof token?.picture === "string" ? token.picture : null;
  return { displayName: name.slice(0, 200), photoUrl: picture?.slice(0, 2048) ?? null };
}

export function memberData(
  uid: string,
  role: "host" | "member",
  profile: { displayName: string; photoUrl: string | null },
) {
  return {
    uid,
    role,
    status: "active",
    displayName: profile.displayName,
    photoUrl: profile.photoUrl,
    joinedAt: FieldValue.serverTimestamp(),
    leftAt: null,
    removedAt: null,
    removedBy: null,
  };
}

/** Membership changes are auditable; entries hold ids only, no personal data. */
export function auditData(type: string, actorUid: string, targetUid: string) {
  return { type, actorUid, targetUid, at: FieldValue.serverTimestamp() };
}
