import { FieldValue } from "firebase-admin/firestore";
import { db } from "./admin";

/**
 * To-do lists are written by the app under Security Rules. The server only
 * tidies them up when membership changes.
 */
export const lists = () => db.collection("lists");

/** Lists of someone who is out of the room become private again. */
export async function unshareLists(roomId: string, ownerUid?: string): Promise<void> {
  const shared = await lists().where("roomId", "==", roomId).get();
  await Promise.all(
    shared.docs
      .filter((d) => !ownerUid || d.data().ownerUid === ownerUid)
      .map((d) => d.ref.update({ roomId: null, access: {} })),
  );
}

/** Drops a deleted account from the lists shared with a room. */
export async function forgetListMember(roomId: string, uid: string): Promise<void> {
  const shared = await lists().where("roomId", "==", roomId).get();
  await Promise.all(
    shared.docs
      .filter((d) => d.data().access?.[uid] !== undefined)
      .map((d) => d.ref.update({ [`access.${uid}`]: FieldValue.delete() })),
  );
}
