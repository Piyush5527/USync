import { db } from "./admin";
import { INVITE_FAILURE_LIMIT, INVITE_FAILURE_WINDOW_MS } from "./config";
import { fail } from "./errors";

const limitRef = (uid: string) => db.collection("rateLimits").doc(uid);

function recentFailures(data: FirebaseFirestore.DocumentData | undefined, now: number): number[] {
  const all = (data?.failures ?? []) as number[];
  return all.filter((t) => t > now - INVITE_FAILURE_WINDOW_MS);
}

export async function assertInviteAttemptsAllowed(uid: string): Promise<void> {
  const snap = await limitRef(uid).get();
  if (recentFailures(snap.data(), Date.now()).length >= INVITE_FAILURE_LIMIT) {
    throw fail("RATE_LIMITED", "Too many failed attempts. Try again in a few minutes.");
  }
}

export async function recordInviteFailure(uid: string): Promise<void> {
  const ref = limitRef(uid);
  await db.runTransaction(async (tx) => {
    const now = Date.now();
    const snap = await tx.get(ref);
    const failures = [...recentFailures(snap.data(), now), now].slice(-INVITE_FAILURE_LIMIT);
    tx.set(ref, { failures });
  });
}
