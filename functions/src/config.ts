/** Must match `functionsRegion` in the Flutter app (lib/core/config). */
export const REGION = "asia-south1";

export const MAX_ROOM_MEMBERS = 6;
export const ROOM_NAME_MAX = 60;

export const INVITE_TTL_MS = 7 * 24 * 60 * 60 * 1000;

/** Failed invitation attempts allowed per user inside the window. */
export const INVITE_FAILURE_LIMIT = 10;
export const INVITE_FAILURE_WINDOW_MS = 10 * 60 * 1000;
