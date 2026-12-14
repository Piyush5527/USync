# Product Requirements

## 1. Purpose
Create an Android-first Flutter app that helps an individual, couple, or family remember important occasions, tasks, and commitments. It combines personal events, shared rooms, Google Calendar synchronization, priority reminders, and lightweight text messaging.

## 2. Confirmed decisions
- The app supports solo use and shared rooms.
- A room can contain up to 6 active members.
- One account can belong to multiple rooms.
- A room host creates an invitation token. Joining requires a valid token.
- The host can remove members.
- A member can leave a room without losing personal events.
- Google Calendar sync is two-way.
- Events are divided into recurring occasions and normal events/tasks.
- Normal-event priorities: Normal, High, Very High.
- High reminders repeat every 2 minutes until acknowledged according to the final acknowledgement rule.
- Very High reminders have no snooze and should attempt an alarm-like full-screen lock-screen alert where Android allows.
- Silent-mode behavior requested: visual interruption should still be attempted; sound may play when device settings permit. The app must not promise to override silent/DND.
- Room messages are text-only for the first release.
- Message priorities: Normal and High.
- Normal message: notify recipient; sender can see read receipt.
- High message: repeat reminder every 2 minutes until read.
- User is open to Firebase or a materially better backend.
- User has a Claude Code subscription and wants AI-assisted development recommendations.

## 3. Personas
### Individual user
Creates personal reminders and syncs them with their Google Calendar without joining a room.

### Couple/family member
Belongs to one or more rooms, sees shared events and messages, and manages their own personal events independently.

### Room host
Creates a room, issues invitation tokens, manages membership, and can remove members.

## 4. Functional requirements

### 4.1 Authentication and profile
- FR-AUTH-01: Users can sign in using Google identity.
- FR-AUTH-02: The app creates or updates an app profile after successful authentication.
- FR-AUTH-03: A user can sign out.
- FR-AUTH-04: The app must explain the distinction between Google sign-in and Google Calendar access. Calendar access requires separate consent.
- FR-AUTH-05: Account deletion and data export policy must be designed before public release.

### 4.2 Personal use
- FR-PER-01: A signed-in user can use the app without creating or joining a room.
- FR-PER-02: Personal events are private by default.
- FR-PER-03: A user can belong to multiple rooms without merging personal events into those rooms.
- FR-PER-04: Leaving or being removed from a room must not delete the user's personal events.

### 4.3 Rooms and membership
- FR-ROOM-01: A user can create a room and becomes its host.
- FR-ROOM-02: Each room has a unique ID and display name.
- FR-ROOM-03: Host can create an invitation token with expiry and/or usage limits (exact policy is an open decision).
- FR-ROOM-04: A user can join only by submitting a valid token.
- FR-ROOM-05: A room has no more than six active members, including the host.
- FR-ROOM-06: Membership creation must be atomic to prevent concurrent joins exceeding capacity.
- FR-ROOM-07: Host can remove a member, subject to safeguards against removing the host without transferring ownership.
- FR-ROOM-08: A member can leave a room.
- FR-ROOM-09: Membership changes are auditable.
- FR-ROOM-10: Removing/leaving a room removes access to room data but does not erase personal data.
- FR-ROOM-11: A user's personal event can be shared into a room only through an explicit action or explicit creation scope.

### 4.4 Events
- FR-EVT-01: Events are displayed in two top-level categories/tabs: Recurring Occasions and Events/Tasks.
- FR-EVT-02: A user can create, view, edit, and delete personal events.
- FR-EVT-03: A user can create shared events in a selected room.
- FR-EVT-04: Event fields include title, description (optional), date, time, time zone, owner/creator, scope, priority where applicable, and timestamps.
- FR-EVT-05: Recurring occasions support recurrence rules. The recurrence editor must support at least yearly recurrence for birthdays/anniversaries; other recurrence patterns are an implementation decision.
- FR-EVT-06: Normal events support Normal, High, and Very High priority.
- FR-EVT-07: App events should be synchronized to a user-authorized Google Calendar.
- FR-EVT-08: Existing events from selected authorized Google Calendars should be imported/displayed in the app.
- FR-EVT-09: The app must distinguish app-owned events from imported Google events and show sync status.
- FR-EVT-10: Editing/deleting an imported event must follow the user's calendar permission and the selected sync policy.
- FR-EVT-11: Recurring event instances must not be duplicated when syncing.
- FR-EVT-12: Users must be able to choose which calendars participate in sync; exact default selection is an open decision.

### 4.5 Notifications and reminders
- FR-NOT-01: Normal event priority sends one notification at the scheduled reminder time.
- FR-NOT-02: High priority repeats notification every 2 minutes until acknowledged, with a configurable safety cap or expiry to prevent indefinite notification storms (exact cap is an open decision).
- FR-NOT-03: Very High priority has no snooze action.
- FR-NOT-04: Very High attempts full-screen, lock-screen presentation on supported Android devices when all required permissions/settings allow.
- FR-NOT-05: App must not claim it can bypass silent mode or Do Not Disturb.
- FR-NOT-06: If full-screen intent, exact alarm, notification, or lock-screen permission is unavailable, show a clear in-app explanation and use the best permitted notification fallback.
- FR-NOT-07: User can dismiss a Very High alert. The exact dismissal semantics across devices and whether a secondary confirmation is required are open decisions.
- FR-NOT-08: Repeating notifications stop when the relevant acknowledgement condition is satisfied, event is cancelled, or expiry policy is reached.
- FR-NOT-09: Notification actions must be authenticated and idempotent.

### 4.6 Room messages
- FR-MSG-01: Members can send text-only messages in a room.
- FR-MSG-02: Message priority is Normal or High.
- FR-MSG-03: Normal messages generate a notification for eligible recipients.
- FR-MSG-04: Sender can see per-recipient read receipts.
- FR-MSG-05: High messages repeat a reminder every 2 minutes for each recipient who has not read the message, subject to platform limits and a safety cap.
- FR-MSG-06: A message is considered read only after a defined client action (recommended: message is opened/visible in the foreground, not merely delivered).
- FR-MSG-07: Read state is per recipient.
- FR-MSG-08: Removed/left members no longer receive new room messages or reminders.
- FR-MSG-09: Message content is not included in logs or analytics.

## 5. Non-functional requirements
- NFR-SEC-01: Enforce authorization on the backend and in Firestore Security Rules.
- NFR-SEC-02: Users can read/write only personal data they own and room data for rooms where they are active members.
- NFR-SEC-03: Invitation tokens must be unguessable, stored hashed where practical, and never logged.
- NFR-SEC-04: OAuth tokens and refresh tokens must be stored securely; never embed server secrets in the app.
- NFR-PRIV-01: Request only necessary scopes and permissions, with contextual explanations.
- NFR-REL-01: Notification delivery is best-effort and dependent on Android, network, OEM, and FCM behavior. The app should detect and explain disabled capabilities.
- NFR-SYNC-01: Calendar sync must be idempotent and recoverable after offline periods.
- NFR-PERF-01: Common screens should remain responsive while data loads or syncs.
- NFR-MAINT-01: Business logic must be testable without Firebase or Android runtime.
- NFR-ACCESS-01: Support scalable text, screen readers, and sufficient contrast.

## 6. Out of scope for first release
- Images, voice notes, attachments, and group calls.
- iOS-specific delivery guarantees.
- AI-generated event suggestions or automatic message composition.
- Complex task assignment/workflow management.
- End-to-end encrypted chat unless separately designed and budgeted.

## 7. Open product decisions — do not silently assume
1. Are events shared with every room member by default, or can the creator select members?
2. Can one event belong to multiple rooms, or must it be copied?
3. What exact fields are required for occasions and normal events?
4. Which recurrence rules are needed beyond yearly?
5. What is the acknowledgement rule for High event reminders: dismiss, mark complete, or open event?
6. Should Very High reminders repeat after dismissal if not marked complete?
7. Should Very High alert sound be user-selectable? What is the maximum alert duration?
8. What is the maximum repeat duration/count for High reminders and High messages?
9. Do messages support editing/deletion, replies, or reactions in MVP?
10. ~~Can host ownership be transferred? What happens if host leaves?~~ **Resolved 2026-12-14:** the host must transfer hosting before leaving; a sole host leaving closes the room.
11. ~~Are invitation tokens single-use, multi-use, expiring, or revocable?~~ **Resolved 2026-12-14:** multi-use, expire after 7 days, revocable by the host.
12. ~~Should room members be able to see each other's email addresses?~~ **Resolved 2026-12-14:** members see name and photo only, never email.
13. Which Google Calendars are selected by default? Should imported events be read-only?
14. How should conflicts resolve when the same event is edited in app and Google Calendar?
15. Should room events sync to every member's Google Calendar, only creator's calendar, or a selected calendar per member?
16. What account/data deletion and retention behavior is required?
17. What countries/regions are targeted for launch and what privacy/legal obligations apply?

## 8. Acceptance criteria (MVP baseline)
- A user can sign in and use personal events without joining a room.
- A host can create a room and a valid invite token.
- A second user can join with that token; a seventh active member cannot join.
- A user can join multiple rooms.
- Host can remove a member; member can leave; personal events remain.
- Personal and room events are visually distinguishable.
- Recurring occasion can be created and its next occurrence is correctly calculated.
- Two-way sync handles create/update/delete without duplicate app-managed events.
- Normal, High, and Very High priorities map to the documented notification behavior and fallback.
- Text message read receipts are per recipient.
- High message reminders stop when recipient reads the message.
- Security tests prove non-members cannot access room data.
