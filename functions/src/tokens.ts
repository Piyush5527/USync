import { createHash, randomInt } from "node:crypto";

/**
 * Invitation code: 8 characters, without the look-alikes 0, O, 1 and I
 * (32^8, about 10^12 codes). Only its SHA-256 is stored, as the id of
 * `inviteCodes/{hash}`, which points to the invite. Guessing is limited by
 * the failed-attempt limit. Must match the app's `invite_code.dart`.
 */
export const CODE_LENGTH = 8;
const ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
const CODE = new RegExp(`^[${ALPHABET}]{${CODE_LENGTH}}$`);

export function newCode(): string {
  return Array.from({ length: CODE_LENGTH }, () => ALPHABET[randomInt(ALPHABET.length)]).join("");
}

export function hashCode(code: string): string {
  return createHash("sha256").update(code).digest("hex");
}

/** Ignores case, spaces and dashes. Null when it cannot be a code. */
export function parseCode(raw: unknown): string | null {
  if (typeof raw !== "string" || raw.length > 64) return null;
  const code = raw.replace(/[\s-]/g, "").toUpperCase();
  return CODE.test(code) ? code : null;
}
