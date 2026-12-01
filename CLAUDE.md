# Claude Code Project Instructions

## Project
Build an Android-first Flutter application for personal and shared events, reminders, and text messaging. It is designed primarily for couples but must support family and small-group use.

## Read these documents first
Before implementing a feature, read the relevant documents:
- `docs/REQUIREMENTS.md`
- `docs/ARCHITECTURE.md`
- `docs/DATABASE_SCHEMA.md`
- `docs/API_SPECIFICATION.md`
- `docs/GOOGLE_CALENDAR_SYNC.md`
- `docs/NOTIFICATION_SYSTEM.md`
- `docs/UI_UX_SPECIFICATION.md`
- `docs/DEVELOPMENT_ROADMAP.md`

Do not treat this file as a replacement for those specifications.

## Non-negotiable product rules
1. A user can use the app alone or join multiple rooms.
2. A room supports at most 6 active members.
3. Joining a room requires a valid invitation token created by that room's host.
4. The host can remove members. A member can leave without losing their personal events.
5. Google Calendar integration is two-way, subject to explicit OAuth consent and user-selected calendar access.
6. Events have two categories:
   - recurring occasions (for example birthdays and anniversaries);
   - normal dated/timed events or tasks.
7. Normal-event priorities are `normal`, `high`, and `very_high`.
8. High-priority reminders repeat at a 2-minute interval until the defined acknowledgement condition is met.
9. Very-high reminders must not offer snooze. They should attempt an alarm-like, lock-screen full-screen experience where Android permits it. Never claim or implement a guaranteed bypass of silent mode, Do Not Disturb, revoked permissions, OEM restrictions, or user controls.
10. Room messages are text-only in the initial release. Message priorities are `normal` and `high`. High-message reminders repeat every 2 minutes until the message is read.
11. A sender should see read receipts. Read status is per recipient, not a single ambiguous room-wide flag.

## Engineering rules
- Use null-safe, sound Dart. Keep code formatted with `dart format`.
- Prefer small, cohesive features and clear separation between presentation, domain, and data layers.
- Do not put Firebase, Google Calendar, or platform-channel calls directly in widgets.
- Define interfaces for external services and provide test doubles.
- Use dependency injection. Avoid global mutable state.
- Handle loading, empty, error, offline, permission-denied, and partial-success states.
- Use server-side authorization for all shared data. Never rely on hidden UI controls as security.
- Never put service-account credentials, private keys, OAuth client secrets, or privileged API keys in the mobile app.
- Do not log message bodies, access tokens, refresh tokens, invitation tokens, or personal event details.
- Do not request every Android permission at first launch. Explain each permission at the point it becomes necessary.
- Do not add a dependency without checking maintenance status, Android compatibility, license, and whether a native integration is required.
- Pin or constrain dependency versions; document why a package is used.
- Keep secrets in environment-specific configuration or a managed secret store, never in Git.

## Claude Code workflow
For each feature:
1. Read the relevant specification and inspect existing code.
2. Summarize the intended change and identify unresolved product decisions.
3. Propose a small implementation plan.
4. Implement the smallest complete vertical slice.
5. Add/update unit, widget, integration, and security tests as appropriate.
6. Run `dart format`, `flutter analyze`, and relevant tests.
7. Report changed files, commands run, test results, known limitations, and any decisions requiring product-owner approval.

Do not silently invent product behavior. If a requirement is ambiguous, record it in `docs/DEVELOPMENT_ROADMAP.md` under Open Decisions and ask before implementing behavior that affects data, privacy, permissions, notifications, or synchronization.

## Architecture boundaries
- Flutter client: UI, local persistence/cache, user interactions, platform permission flows.
- Firebase Authentication: identity and sign-in.
- Cloud Firestore: app-owned user, room, event, message, and delivery/read state.
- Cloud Functions or Cloud Run: privileged validation, invitation handling, notification scheduling, sync coordination where appropriate.
- Firebase Cloud Messaging: remote push delivery, not the source of truth for whether an event/message was read.
- Google Calendar API: external calendar source/sink, accessed only after explicit user authorization.
- Android native Kotlin/platform integration: only where Flutter plugins cannot meet lock-screen/full-screen/alarm requirements.

## Important Android limitation
Full-screen intents, exact alarms, notification permissions, lock-screen visibility, audio behavior, and foreground execution are governed by Android version, Play policy, device settings, and OEM behavior. Implement graceful fallbacks and permission education. Never promise that an app can force sound through silent mode or DND.

## Definition of done
A feature is not done until:
- acceptance criteria in the relevant spec are met;
- authorization and privacy behavior are tested;
- offline/error/permission-denied states are handled;
- relevant tests pass;
- analytics/logging contain no sensitive payloads;
- docs are updated;
- known limitations are stated.

## Android Compatibility
- Minimum supported Android version: Android 7.0 (Nougat)
- Minimum SDK: API 24
- Target SDK: Latest stable version required by Google Play
- Test notification and background-sync behavior on Android 7 through current Android versions.
- Verify every Flutter plugin supports API 24 before adding it.
- Do not increase minSdkVersion without documenting the reason.
