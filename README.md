# Shared Events — Flutter Android App

A personal and shared events/reminders app designed for couples and families. Users can manage personal events, create or join small rooms, share events, and exchange text messages with read receipts.

## Status
Milestones 1 to 3 are code complete (M3, rooms, still needs a backend deploy; see below). Foundation: app shell, theme, navigation, Google sign-in through Firebase Auth (with a local demo mode when Firebase is not configured), and personal occasions and events (yearly recurrence, priorities) stored in Firestore. Sign-in and saving an event to Firestore work on a physical phone, and the Firestore rules are published. Rooms (create, invitation codes, join, leave, remove, transfer host, 6-member cap) are built in the app and in `functions/` (Cloud Functions, TypeScript) but need a deploy before they work against Firebase. Notifications, Google Calendar sync and messages are not built yet. See `docs/DECISIONS.md` for the work log, decisions, current state and known limitations.

## Product principles
- Useful for one person as well as a shared room.
- Personal events remain personal unless explicitly shared.
- A user may belong to multiple rooms.
- Room size is capped at six active members.
- Google Calendar sync is two-way and permission-based.
- Notifications must be reliable but must respect Android and user-controlled settings.

## Documentation
Start with:
1. `CLAUDE.md` — instructions for Claude Code.
2. `docs/REQUIREMENTS.md` — what the product must do.
3. `docs/ARCHITECTURE.md` — recommended technical design.
4. `docs/DATABASE_SCHEMA.md` — data model and access boundaries.
5. `docs/API_SPECIFICATION.md` — backend operations.
6. `docs/GOOGLE_CALENDAR_SYNC.md` — Calendar authorization and sync.
7. `docs/NOTIFICATION_SYSTEM.md` — reminder and message notification behavior.
8. `docs/UI_UX_SPECIFICATION.md` — screens and flows.
9. `docs/DEVELOPMENT_ROADMAP.md` — milestones, testing, and open decisions.
10. `docs/DECISIONS.md` — work log, decisions made, current state, how to run and deploy, known limitations.

## Suggested initial stack
The initial recommendation is Flutter/Dart + Firebase Authentication + Cloud Firestore + Firebase Cloud Messaging + Cloud Functions. Validate current package versions, pricing, Android requirements, and Google API policies before implementation. Do not consider this stack immutable; see `docs/ARCHITECTURE.md`.

## Getting started
```bash
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
flutter run
```
Android builds need JDK 17 or newer (not Java 8): run `flutter config --jdk-dir <path>`. Each developer downloads their own `android/app/google-services.json` from the Firebase console (it is git-ignored). Without it the app runs in a local demo mode. There are no automated tests for the Firestore security rules or the Cloud Functions (see `docs/DECISIONS.md`, D17).

### Room backend (Cloud Functions)
Rooms need the functions in `functions/` deployed. This needs the Firebase **Blaze** plan, the Firebase CLI (`npm install -g firebase-tools`) and `firebase login`:
```bash
cd functions
npm install --engine-strict=false   # local Node 24; the deployed runtime is Node 22
npm run build
cd ..
firebase deploy --only functions,firestore:rules --project usync-bf679
```
Details and the current state of every milestone are in `docs/DECISIONS.md` §8.

## Code layout
```text
lib/
  app/        composition root (providers.dart), router, theme
  core/       errors, logging, time (CalendarDate, time zones), utils
  shared/     reusable widgets (AppCard, AppButton, AppBadge, UserAvatar, state views, form widgets)
  features/   auth, events, rooms, settings; each split into domain / data / presentation
functions/    Cloud Functions (TypeScript) for rooms: trusted membership and invitation logic
```

## Configuration
Create environment-specific configuration for Firebase and Google OAuth. Do not commit secrets. Use separate development, staging, and production Firebase projects.

## Current scope
Android is the first target. Keep the architecture portable where reasonable, but do not delay Android delivery to implement iOS-specific behavior.
