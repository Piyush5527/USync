/// Mirrors the server (`functions/src/tokens.ts`), which is authoritative.
const inviteCodeLength = 8;

/// No 0, O, 1 or I: they are easy to confuse.
const inviteCodeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

/// Ignores case, spaces and dashes, so a typed or pasted code still works.
String normalizeInviteCode(String raw) =>
    raw.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();
