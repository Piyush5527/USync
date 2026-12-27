# Backend API / Cloud Function Specification

## 1. General conventions
Use callable HTTPS functions or authenticated HTTPS endpoints for privileged operations. Validate Firebase Auth identity, App Check where applicable, input schema, membership, and rate limits on every request. Return stable error codes; never expose internal stack traces.

All mutations should be idempotent where retries are possible. Use request IDs/idempotency keys for invite redemption, message sends, and calendar sync jobs.

## 2. Proposed operations

### Rooms
- `createRoom({ name })`
  - Auth required.
  - Creates room and host membership atomically.
  - Returns room ID and initial invite metadata.
- `createInvite({ roomId, expiresAt?, maxUses? })`
  - Host only.
  - Generates high-entropy token; stores hash only.
  - Returns raw token once to host.
- `joinRoom({ token })`
  - Auth required.
  - Validates token, expiry, revocation, use limit, and capacity atomically.
  - Prevents duplicate membership.
- `leaveRoom({ roomId })`
  - Active member only.
  - Host departure requires ownership-transfer or room-closure policy.
- `removeRoomMember({ roomId, memberUid })`
  - Host only.
  - Cannot remove host unless transfer policy is used.

Implemented in `functions/` (callable, region `asia-south1`). Beyond the operations above:
- `previewInvite({ token })`: validates a token and returns room name, host name, member count and whether it is full, without joining. Counts toward the failed-attempt limit.
- `revokeInvite({ roomId, inviteId })`: host only.
- `transferHost({ roomId, newHostUid })`: host only; the new host must be an active member.
- `createInvite` returns `{ inviteId, token, expiresAtMillis }`; the token is shown once. Invitations are multi-use and last 7 days.
- `leaveRoom`: a host with other members gets `HOST_TRANSFER_REQUIRED`; a sole host leaving archives the room.
- `removeRoomMember`: the host cannot remove themself (`HOST_ACTION_REQUIRED`). A removed person needs an invitation created after the removal to rejoin.
- Errors carry the stable code in `details.code`. More than 10 failed invitation attempts in 10 minutes returns `RATE_LIMITED`.

### Events
- `createRoomEvent({ roomId, event })`
- `updateRoomEvent({ roomId, eventId, patch, expectedVersion })`
- `deleteRoomEvent({ roomId, eventId })`
- Personal event operations may be direct user-owned Firestore writes if rules and validation are sufficient; server validation is recommended for scheduling side effects.
- Validate date/time, recurrence, time zone, priority, and scope.

### Messages
- `sendRoomMessage({ roomId, text, priority, clientMessageId })`
  - Active member only.
  - Enforce text length, rate limits, and allowed priority.
  - Creates message and per-recipient receipt documents.
  - Schedules high-priority reminders for eligible recipients.
- `markMessageRead({ roomId, messageId })`
  - Recipient only.
  - Idempotently sets read timestamp.
  - Cancels that recipient's repeat reminders.
- `deleteRoomMessage({ roomId, messageId })`
  - Sender or host according to final policy.
  - Must preserve audit/read semantics as required.

Implemented (2026-12-23): `sendRoomMessage` as above, and `markMessagesRead({ roomId, messageIds })` in place of `markMessageRead`. `deleteRoomMessage` is not built.

Invitation codes (2026-12-25): `createInvite` returns an 8-character `token`; `previewInvite` and `joinRoom` take it as `token`.

### Calendar
- `startCalendarSync({ connectionId, direction, calendarIds? })`
- `syncCalendarChanges({ connectionId, syncToken? })`
- `disconnectCalendar({ connectionId, revokeProviderGrant? })`
- Use incremental sync where supported; handle expired sync tokens with a full resync.
- If backend manages refresh tokens, these endpoints must never return them to the client.

## 3. Notification worker
A scheduled worker or task queue processes due notification jobs:
1. Load job and source event/message.
2. Confirm job is still active and not expired.
3. Confirm recipient remains eligible (active room member, not sender, not already read).
4. Confirm the reminder is still relevant.
5. Send FCM data/notification payload with a stable notification ID.
6. Increment attempt count and calculate next attempt.
7. Stop at acknowledgement, cancellation, expiry, or safety cap.

Do not use an unbounded Firestore scan every two minutes. Use Cloud Tasks or another managed task queue for per-recipient scheduled work where appropriate. Ensure retry behavior is idempotent.

## 4. Error codes
Suggested stable codes:
- `UNAUTHENTICATED`
- `PERMISSION_DENIED`
- `ROOM_NOT_FOUND`
- `INVITE_INVALID`
- `INVITE_EXPIRED`
- `INVITE_REVOKED`
- `ROOM_FULL`
- `ALREADY_MEMBER`
- `HOST_ACTION_REQUIRED`
- `HOST_TRANSFER_REQUIRED`
- `INVALID_EVENT`
- `INVALID_RECURRENCE`
- `MESSAGE_TOO_LONG`
- `RATE_LIMITED`
- `SYNC_REAUTH_REQUIRED`
- `SYNC_CONFLICT`
- `RESOURCE_VERSION_MISMATCH`

## 5. Security and abuse controls
- Rate-limit invite attempts and message creation.
- Make invitation tokens high entropy and one-time display.
- Enforce six-member capacity transactionally.
- Never trust client-provided membership roles.
- Validate message size and reject empty/whitespace-only content.
- Prevent a sender from marking another recipient's message receipt as read.
- Ensure notification jobs stop on member removal/leave.
- Keep operational logs free of message text, OAuth tokens, invite tokens, and private event titles.

## Account
- `deleteAccount()` (callable, signed in): removes the caller's data and sign-in. See `DECISIONS.md`, "About and account deletion". Safe to call again after a failure.

## Photos
- `setProfilePhoto({photo})`: a JPEG or PNG data URL, or null to remove. Copies it to the caller's room member entries.
- `setRoomPhoto({roomId, photo})`: active members only.
