import { FieldValue } from "firebase-admin/firestore";
import { onCall } from "firebase-functions/v2/https";
import { db } from "./admin";
import { REGION } from "./config";
import { fail } from "./errors";
import { pushToUser } from "./push";
import { memberRef, profileOf, requireRoomId, requireUid, roomRef } from "./refs";

const options = { region: REGION };

const TEXT_MAX = 1000;
const PER_MINUTE = 30;
const MESSAGE_ID = /^[A-Za-z0-9]{20}$/;

const messageRef = (roomId: string, messageId: string) =>
  roomRef(roomId).collection("messages").doc(messageId);

function requireMessageId(value: unknown): string {
  if (typeof value !== "string" || !MESSAGE_ID.test(value)) {
    throw fail("INVALID_ARGUMENT", "Invalid message.");
  }
  return value;
}

export const sendRoomMessage = onCall(options, async (request) => {
  const uid = requireUid(request);
  const roomId = requireRoomId(request.data?.roomId);
  const messageId = requireMessageId(request.data?.clientMessageId);
  const text = typeof request.data?.text === "string" ? request.data.text.trim() : "";
  if (text.length === 0 || text.length > TEXT_MAX) {
    throw fail("INVALID_ARGUMENT", `Messages must be 1-${TEXT_MAX} characters.`);
  }
  const priority: unknown = request.data?.priority;
  if (priority !== "normal" && priority !== "high") {
    throw fail("INVALID_ARGUMENT", "Invalid priority.");
  }
  const senderName = profileOf(request).displayName;
  const limitRef = db.collection("rateLimits").doc(`message_${uid}`);

  const recipients = await db.runTransaction(async (tx) => {
    const [member, existing, limit, members] = await Promise.all([
      tx.get(memberRef(roomId, uid)),
      tx.get(messageRef(roomId, messageId)),
      tx.get(limitRef),
      tx.get(roomRef(roomId).collection("members").where("status", "==", "active")),
    ]);
    if (member.data()?.status !== "active") {
      throw fail("PERMISSION_DENIED", "You are not a member of this room.");
    }
    // A retry of a message that already arrived: nothing more to do.
    if (existing.exists) {
      if (existing.data()!.senderUid !== uid) {
        throw fail("INVALID_ARGUMENT", "Invalid message.");
      }
      return [];
    }
    const now = Date.now();
    const recent = ((limit.data()?.sent ?? []) as number[]).filter((t) => t > now - 60_000);
    if (recent.length >= PER_MINUTE) {
      throw fail("RATE_LIMITED", "You are sending too fast. Wait a minute.");
    }

    const others = members.docs.map((d) => d.id).filter((id) => id !== uid);
    tx.set(limitRef, { sent: [...recent, now] });
    tx.set(messageRef(roomId, messageId), {
      senderUid: uid,
      senderName,
      text,
      priority,
      createdAt: FieldValue.serverTimestamp(),
      // Who may read it: people who join later do not see it.
      participantUids: [uid, ...others],
      recipientUids: others,
      readBy: {},
    });
    return others;
  });

  await Promise.all(
    recipients.map((to) =>
      pushToUser(to, { type: "message", roomId, messageId, senderName, priority }),
    ),
  );
  return { messageId };
});

export const markMessagesRead = onCall(options, async (request) => {
  const uid = requireUid(request);
  const roomId = requireRoomId(request.data?.roomId);
  const raw: unknown = request.data?.messageIds;
  if (!Array.isArray(raw) || raw.length === 0 || raw.length > 100) {
    throw fail("INVALID_ARGUMENT", "Invalid messages.");
  }
  const ids = [...new Set(raw.map(requireMessageId))];

  const read = await db.runTransaction(async (tx) => {
    const member = await tx.get(memberRef(roomId, uid));
    if (member.data()?.status !== "active") {
      throw fail("PERMISSION_DENIED", "You are not a member of this room.");
    }
    const snaps = await tx.getAll(...ids.map((id) => messageRef(roomId, id)));
    // Only a recipient marks their own receipt, and only once.
    const unread = snaps.filter((s) => {
      const data = s.data();
      return data && (data.recipientUids as string[]).includes(uid) && !data.readBy?.[uid];
    });
    for (const snap of unread) {
      tx.update(snap.ref, { [`readBy.${uid}`]: FieldValue.serverTimestamp() });
    }
    return unread.filter((s) => s.data()!.priority === "high").map((s) => s.id);
  });

  // Stops the repeats on the reader's other devices.
  if (read.length > 0) {
    await pushToUser(uid, { type: "read", roomId, messageIds: read.join(",") });
  }
  return { ok: true };
});
