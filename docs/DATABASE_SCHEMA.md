# Database Schema — Firestore Proposal

## 1. Design principles
- User-owned personal data is separate from room-owned shared data.
- Membership is explicit and queryable.
- Read receipts are per recipient.
- Server-owned fields are written only by trusted backend functions.
- Store timestamps in UTC; store IANA time-zone IDs for intended local-time behavior.
- Use stable document IDs and idempotency keys for sync and notification operations.

## 2. Proposed collections

```text
users/{uid}
  displayName
  email
  photoUrl
  createdAt
  updatedAt
  preferences: { timeZone, notificationPreferences }

users/{uid}/calendarConnections/{connectionId}
  provider: "google"
  googleAccountEmail
  grantedScopes[]
  selectedCalendarIds[]
  syncEnabled
  tokenState
  lastSuccessfulSyncAt
  createdAt
  updatedAt

users/{uid}/personalEvents/{eventId}
  title
  description
  category: "occasion" | "event"
  priority: "normal" | "high" | "very_high" | null
  startAtUtc
  endAtUtc
  timeZone
  allDay
  recurrenceRule     # FREQ=DAILY | WEEKLY | MONTHLY for tasks, YEARLY for occasions
  scope: "personal"
  source: "app" | "google"
  googleCalendarId
  googleEventId
  googleRecurringEventId
  syncState
  createdBy
  createdAt
  updatedAt
  deletedAt
  completedAt        # tasks only; absent until marked done or the series is ended
  doneThrough        # "YYYY-MM-DD"; latest repeat marked done on its own
                     # A to-do with no date: allDay false, date/startAtUtc/timeZone null

rooms/{roomId}
  name
  hostUid
  status: "active" | "archived"
  memberCount
  createdAt
  updatedAt

rooms/{roomId}/members/{uid}
  uid
  role: "host" | "member"
  status: "active" | "left" | "removed"
  joinedAt
  leftAt
  removedAt
  removedBy

rooms/{roomId}/events/{eventId}
  # Event fields similar to personalEvents, plus:
  scope: "room"
  createdBy
  visibility: "all_members" | "selected_members"  # confirm product decision
  attendeeUids[]

rooms/{roomId}/messages/{messageId}
  senderUid
  text
  priority: "normal" | "high"
  createdAt
  updatedAt
  deletedAt
  reminderExpiresAt
  status: "active" | "cancelled"

rooms/{roomId}/messages/{messageId}/receipts/{recipientUid}
  recipientUid
  deliveredAt
  readAt
  lastReminderAt
  reminderCount

rooms/{roomId}/invites/{inviteId}
  tokenHash
  createdBy
  createdAt
  expiresAt
  maxUses
  useCount
  revokedAt

users/{uid}/notificationJobs/{jobId}
  kind: "event" | "message"
  sourcePath
  scheduledAt
  nextAttemptAt
  expiresAt
  status: "scheduled" | "active" | "cancelled" | "completed"
  attemptCount
  idempotencyKey
```

### Implemented for rooms (2026-12-14)
Written only by Cloud Functions; clients cannot write these paths.
```text
users/{uid}/roomMemberships/{roomId}     # index of the user's active rooms
  roomId, name, role: "host" | "member", joinedAt

rooms/{roomId}/members/{uid}
  uid, role, status: "active" | "left" | "removed", displayName, photoUrl,
  joinedAt, leftAt, removedAt, removedBy        # name and photo only; no email

rooms/{roomId}/invites/{inviteId}
  tokenHash (SHA-256 of the secret), createdBy, createdAt, expiresAt (7 days),
  maxUses (null), useCount, revokedAt            # raw token is never stored

rooms/{roomId}/audit/{auditId}
  type, actorUid, targetUid, at                  # ids only; not readable by clients

rateLimits/{uid}                                  # failed invitation attempts; server only
  failures: [epoch millis]
```
`rooms/{roomId}.status` is `"active"` or `"archived"` (set when the last member leaves). Invitation token format: `<roomId>.<inviteId>.<secret>`.

## 3. Notes and cautions
- Do not store raw invitation tokens. Store a cryptographic hash and compare a hash of the submitted token.
- Avoid a public `memberCount` as authoritative. Maintain it transactionally or compute it from membership documents. Capacity enforcement must happen in a trusted transaction.
- Do not store all room member read receipts as a single array on the message. A subcollection scales better and supports per-recipient state.
- Avoid storing Google refresh tokens in Firestore documents readable by clients. If backend-managed OAuth is used, store encrypted tokens in a restricted server-only store with strict access.
- A user's imported Google event may need a local mirror. Preserve the Google event ID and calendar ID to avoid duplicates.
- Soft deletion and tombstones are useful for sync reconciliation. Define retention and purge policies.
- For room events, decide whether each member receives a calendar copy and how event ownership is represented before building fan-out sync.

Added 2026-12-25: `inviteCodes/{sha256(code)}` holds `roomId`, `inviteId`, `expiresAt`. Cloud Functions only; clients have no access. It replaces `tokenHash` on the invite.

## 4. Security rules intent
Rules should enforce:
- A user can read/update their own profile and personal events.
- A user can read their own calendar connection metadata, but never server-held secrets.
- Only active room members can read room content.
- Only active members can create messages/events, subject to product permissions.
- Only host can modify room metadata, create/revoke invite tokens, and remove members.
- Clients cannot change `hostUid`, roles, membership status of other users, member count, token hash, notification job status, or trusted server timestamps.
- Only backend code can create notification jobs and alter delivery/read reminder counters when server-controlled.
- A receipt can be marked read only by the matching recipient, and only after the app confirms the message was opened/visible.
- Removed/left users lose access immediately according to rules.

Treat the above as policy intent, not copy-paste-ready rules. Implement and test concrete Firestore Rules with emulator-based tests. Rules must account for queries; Firestore rules are not filters.

## 5. Indexes
Likely composite indexes:
- personal events by `startAtUtc` and category.
- room events by `startAtUtc`.
- room messages by `createdAt`.
- notification jobs by `status` and `nextAttemptAt`.
Create indexes only after validating actual query patterns.

## 6. Example document: room event
```json
{
  "title": "Anniversary dinner",
  "category": "occasion",
  "priority": null,
  "startAtUtc": "Timestamp",
  "timeZone": "Asia/Kolkata",
  "allDay": false,
  "recurrenceRule": "FREQ=YEARLY",
  "scope": "room",
  "createdBy": "firebase-auth-uid",
  "source": "app",
  "syncState": "pending"
}
```

## 7. Data lifecycle
- Leaving a room changes membership status and revokes future room access; it does not delete the user's personal event documents.
- Removing a member records who removed them and when.
- Account deletion must define what happens to authored room messages/events. Options include anonymizing authored content, transferring ownership, or deletion. This is an open policy decision.

## Added 2026-12-27
- `users/{uid}/profile/photo`: `{photo, updatedAt}`; owner reads, Cloud Functions write.
- `rooms/{roomId}.photoUrl` and `users/{uid}/roomMemberships/{roomId}.photoUrl`: the room's photo.
- `lists/{listId}`: `{title, ownerUid, ownerName, roomId|null, defaultAccess, access{uid: view|edit}, createdAt, updatedAt}`.
- `lists/{listId}/items/{itemId}`: `{text, done, createdBy, createdAt, updatedAt}`.
