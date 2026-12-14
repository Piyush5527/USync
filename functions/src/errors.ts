import { FunctionsErrorCode, HttpsError } from "firebase-functions/v2/https";

/** Stable codes from docs/API_SPECIFICATION.md; the app reads `details.code`. */
export type AppErrorCode =
  | "UNAUTHENTICATED"
  | "PERMISSION_DENIED"
  | "ROOM_NOT_FOUND"
  | "INVITE_INVALID"
  | "INVITE_EXPIRED"
  | "INVITE_REVOKED"
  | "ROOM_FULL"
  | "ALREADY_MEMBER"
  | "HOST_ACTION_REQUIRED"
  | "HOST_TRANSFER_REQUIRED"
  | "RATE_LIMITED"
  | "INVALID_ARGUMENT";

const statusFor: Record<AppErrorCode, FunctionsErrorCode> = {
  UNAUTHENTICATED: "unauthenticated",
  PERMISSION_DENIED: "permission-denied",
  ROOM_NOT_FOUND: "not-found",
  INVITE_INVALID: "not-found",
  INVITE_EXPIRED: "failed-precondition",
  INVITE_REVOKED: "failed-precondition",
  ROOM_FULL: "failed-precondition",
  ALREADY_MEMBER: "already-exists",
  HOST_ACTION_REQUIRED: "failed-precondition",
  HOST_TRANSFER_REQUIRED: "failed-precondition",
  RATE_LIMITED: "resource-exhausted",
  INVALID_ARGUMENT: "invalid-argument",
};

export function fail(code: AppErrorCode, message: string): HttpsError {
  return new HttpsError(statusFor[code], message, { code });
}

export function errorCodeOf(error: unknown): AppErrorCode | undefined {
  if (!(error instanceof HttpsError)) return undefined;
  const details = error.details as { code?: AppErrorCode } | undefined;
  return details?.code;
}
