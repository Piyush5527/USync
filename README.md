# Shared Events — Flutter Android App

A personal and shared events/reminders app designed for couples and families. Users can manage personal events, create or join small rooms, share events, and exchange text messages with read receipts.

## Status
Product specification and project-instruction starter pack. This repository is not yet an implemented application.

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

## Suggested initial stack
The initial recommendation is Flutter/Dart + Firebase Authentication + Cloud Firestore + Firebase Cloud Messaging + Cloud Functions. Validate current package versions, pricing, Android requirements, and Google API policies before implementation. Do not consider this stack immutable; see `docs/ARCHITECTURE.md`.

## Getting started (once code exists)
```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

## Configuration
Create environment-specific configuration for Firebase and Google OAuth. Do not commit secrets. Use separate development, staging, and production Firebase projects.

## Current scope
Android is the first target. Keep the architecture portable where reasonable, but do not delay Android delivery to implement iOS-specific behavior.
