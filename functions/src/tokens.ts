import { createHash, randomBytes, timingSafeEqual } from "node:crypto";

/**
 * Invitation token = `<roomId>.<inviteId>.<secret>`.
 * Only the SHA-256 of the secret is stored. The ids are not secret; they let
 * the server load the invite directly instead of searching for it.
 */
export interface ParsedToken {
  roomId: string;
  inviteId: string;
  secret: string;
}

const DOC_ID = /^[A-Za-z0-9]{20}$/;
const SECRET = /^[A-Za-z0-9_-]{22}$/;

export function newSecret(): string {
  return randomBytes(16).toString("base64url");
}

export function hashSecret(secret: string): string {
  return createHash("sha256").update(secret).digest("hex");
}

export function buildToken(roomId: string, inviteId: string, secret: string): string {
  return `${roomId}.${inviteId}.${secret}`;
}

export function parseToken(raw: unknown): ParsedToken | null {
  if (typeof raw !== "string") return null;
  const parts = raw.trim().split(".");
  if (parts.length !== 3) return null;
  const [roomId, inviteId, secret] = parts;
  if (!DOC_ID.test(roomId) || !DOC_ID.test(inviteId) || !SECRET.test(secret)) {
    return null;
  }
  return { roomId, inviteId, secret };
}

export function hashesMatch(stored: unknown, candidate: string): boolean {
  if (typeof stored !== "string") return false;
  const a = Buffer.from(stored, "hex");
  const b = Buffer.from(candidate, "hex");
  return a.length === b.length && timingSafeEqual(a, b);
}
