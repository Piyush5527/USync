import { getMessaging } from "firebase-admin/messaging";
import { db } from "./admin";

const devices = (uid: string) => db.collection("users").doc(uid).collection("devices");

/**
 * Data-only push to every device of a user. Never put message text in `data`.
 * Failures are logged without content and do not fail the caller.
 */
export async function pushToUser(uid: string, data: Record<string, string>): Promise<void> {
  try {
    const tokens = (await devices(uid).limit(20).get()).docs.map((d) => d.id);
    if (tokens.length === 0) return;
    const result = await getMessaging().sendEachForMulticast({
      tokens,
      data: { ...data, recipientUid: uid },
      android: { priority: "high" },
    });
    const gone = tokens.filter(
      (_, i) =>
        result.responses[i]?.error?.code === "messaging/registration-token-not-registered",
    );
    await Promise.all(gone.map((token) => devices(uid).doc(token).delete()));
    if (result.failureCount > gone.length) {
      const codes = result.responses.map((r) => r.error?.code).filter(Boolean);
      console.warn("push_failed", { codes });
    }
  } catch (error) {
    console.warn("push_failed", { code: (error as { code?: string }).code });
  }
}
