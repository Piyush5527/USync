# UI / UX Specification

## 1. Navigation proposal
Main app navigation:
- Home/Events
- Messages (visible when a room is selected or when room context exists)
- Rooms selector
- Settings/Profile

Within Events, use two top tabs:
1. Occasions — birthdays, anniversaries, recurring dates.
2. Events & Tasks — dated/timed events with Normal, High, Very High priority.

For a room context, the bottom navigation should expose Events and Messages as requested. Personal mode should still work without a room.

Implemented so far (2026-12-14): the bottom navigation has **Events**, **Rooms** and **Settings**. Messages and the room selector are not built yet. The Rooms tab lists the user's rooms with Create room and Join with code; room details show members (name and photo, host badge), the member count out of 6, and host-only invitation, remove-member and make-host controls.

## 2. Screen inventory

### Authentication
- Welcome screen with Google sign-in.
- Explain that Calendar permission is requested separately later.

### Onboarding
- Profile confirmation.
- Choice: continue solo or create/join a room.
- Calendar sync setup can be skipped and enabled later.
- Notification permissions are requested contextually, not all at once.

### Room setup
- Create room: name, create.
- Invite screen: token/code, copy/share action, expiry/use information if implemented.
- Join room: enter/paste token; show room identity and member count before confirmation.
- Room details: member list, host indicator, leave room, host-only remove-member actions.

### Events
- Events dashboard with personal/room scope selector.
- Occasions tab with next occurrence and recurrence indicator.
- Events & Tasks tab with date grouping and priority label.
- Event details with edit/delete, scope, calendar sync status, and reminder settings.
- Create/edit event form.
- Recurrence editor.
- Calendar connection and calendar selection screens.

### Messages
- Room message list.
- Compose text-only message.
- Priority selector Normal/High.
- Message details/read-receipt view showing each member's read status.
- Clearly distinguish sent, delivered (if available), and read.

### Settings
- Account and sign-out.
- Connected Google account/calendar management.
- Notification diagnostics and priority behavior.
- Privacy and lock-screen preview controls.
- Room management.
- Data export/delete entry points when implemented.

## 3. Core user journeys

### Solo user
1. Sign in with Google.
2. Skip room setup.
3. Optionally connect Google Calendar.
4. Create personal occasion or event.
5. Grant notification permission when prompted in context.
6. Receive reminder and acknowledge/dismiss.

### Create and invite a room
1. User creates a room and becomes host.
2. Backend returns a high-entropy invite token.
3. Host shares token outside the app.
4. Invitee signs in, enters token, reviews room name/host/member count.
5. Backend validates token and room capacity, then joins atomically.

### Join multiple rooms
- Room selector lists all active memberships.
- Personal events remain accessible independently.
- Switching room context changes shared events/messages, not the user's personal data.

### Send message and read receipt
1. Member selects room and writes text.
2. Chooses Normal or High.
3. Backend creates message and per-recipient receipts.
4. Recipient receives notification.
5. When recipient opens and views message, receipt becomes read.
6. Sender sees per-recipient read status.
7. High reminder schedule stops for that recipient.

## 4. Form validation
- Room name: non-empty, length limit to be selected.
- Invite token: trim whitespace; never log it.
- Event title: required.
- Date/time: validate end after start where applicable.
- Time zone: persist IANA zone.
- Message: non-empty; enforce server and client length limit.
- High/Very High priority: show explanation of repeat/alert behavior before first use.

## 5. UX states
Every data screen should cover:
- loading;
- empty state with useful next action;
- populated state;
- offline/cached state;
- permission denied;
- sync error;
- retrying;
- access revoked (room membership or Calendar grant);
- deleted/removed content;
- stale data/conflict.

## 6. Accessibility and privacy
- Support larger font sizes and screen readers.
- Avoid color-only priority indicators; include labels/icons.
- Let users hide message content on lock-screen previews.
- Explain what room members can see before sharing an event.
- Clearly indicate personal vs shared scope at create/edit time.
- Avoid accidentally sharing private calendar events into a room.

## 7. Visual direction
Use a warm, calm, trustworthy interface suitable for couples and families. Keep priority styling clear but not alarmist. The Very High state should be visually distinct while preserving system permission boundaries. Avoid overly playful visuals that reduce clarity for important reminders.
