# Technical Architecture

## 1. Recommended baseline
Recommended first implementation:
- Flutter + Dart for Android client.
- Firebase Authentication with Google sign-in.
- Cloud Firestore for application data and realtime room updates.
- Cloud Functions (2nd gen) or Cloud Run for trusted backend operations and scheduled work.
- Firebase Cloud Messaging (FCM) for remote notifications.
- Firebase App Check to reduce abuse from unauthorized clients.
- Android Kotlin platform integration only for capabilities that cannot be delivered reliably by a maintained Flutter plugin.
- Google Calendar API for external calendar synchronization.

This is a recommendation, not a locked decision. Compare Firebase with Supabase before production commitment. For this app's realtime membership/message/event needs and FCM integration, Firebase is likely the lowest-friction MVP choice. Supabase may be preferable if SQL joins, relational reporting, portability, and self-hosting are higher priorities. Neither backend removes Android notification restrictions or Google OAuth complexity.

## 2. Logical architecture

```mermaid
flowchart TB
  subgraph Android["Android device"]
    UI["Flutter UI"]
    Domain["Domain/use cases"]
    Repo["Repositories"]
    Local["Local cache / queue"]
    Native["Kotlin platform bridge"]
    UI --> Domain --> Repo
    Repo <--> Local
    Domain <--> Native
  end

  subgraph Firebase["Firebase / Google Cloud"]
    Auth["Firebase Auth"]
    DB["Cloud Firestore"]
    Fn["Cloud Functions / Cloud Run"]
    FCM["Firebase Cloud Messaging"]
    Sched["Scheduled jobs / task queue"]
  end

  Cal["Google Calendar API"]
  UI --> Auth
  Repo <--> DB
  Repo --> Fn
  Fn <--> DB
  Fn --> FCM
  Sched --> Fn
  Fn <--> Cal
  FCM --> Android
```

## 3. Flutter code organization
Use feature-first organization with clean boundaries. Suggested structure:

```text
lib/
  app/
    app.dart
    router.dart
    theme/
  core/
    errors/
    logging/
    network/
    permissions/
    time/
    utils/
  features/
    auth/
      data/
      domain/
      presentation/
    onboarding/
    rooms/
    events/
    calendar_sync/
    notifications/
    messages/
    settings/
  shared/
    widgets/
    models/
```

Within each feature:
- `presentation`: screens, widgets, view models/controllers.
- `domain`: entities, repository interfaces, use cases, validation.
- `data`: DTOs, data sources, repository implementations, mappers.

Do not let widgets call Firestore directly. Use repositories and use cases.

Implemented so far (see `DECISIONS.md`): `app/` holds the composition root (`providers.dart`), `router.dart` and `theme/`; `core/` holds `errors`, `logging`, `time` and `utils`; `shared/widgets/` holds the reusable UI; `features/` has `auth`, `events` and `settings`. Repository interfaces live in `domain/`; local or demo implementations live in `data/` and are replaced by the Firebase ones when Firebase is configured (`app/firebase_overrides.dart`).

Rooms add a `features/rooms` feature and a backend in `functions/` (Cloud Functions, TypeScript, Node 22, region `asia-south1`). The app reads rooms from Firestore through `RoomRepository` and changes them only through `RoomActions`, which calls the functions; Firestore rules deny all client writes to room data. Demo mode and tests use `InMemoryRoomService`, a local copy of the same rules. See `DECISIONS.md` D18 to D24.

## 4. State management and navigation
Select one state-management approach and use it consistently. Recommended candidates:
- Riverpod: good dependency injection, testability, and async state composition.
- Bloc: explicit event/state transitions and established team conventions.

Recommendation: Riverpod for a small/medium greenfield app unless the team already has strong Bloc expertise. Use `go_router` for navigation. Confirm current package maintenance and compatibility before pinning versions.

## 5. Persistence and offline
- Firestore offline persistence can support cached reads and queued writes, but app behavior must be tested under reconnect/conflict conditions.
- Consider a local database (for example Drift or Isar) only if requirements demand robust local queries, complex recurrence calculations, or durable notification scheduling independent of Firestore cache.
- Keep local notification schedule state recoverable from canonical event data.
- Do not treat local notification delivery as proof that a remote user received or read something.
- Store timestamps in UTC plus an IANA time-zone identifier for event-local scheduling. All-day dates should be represented as dates, not midnight UTC timestamps.

## 6. Backend responsibilities
Use trusted backend functions for:
- creating/joining rooms and enforcing six-member capacity atomically;
- generating, hashing, validating, expiring, and revoking invitation tokens;
- host-only member removal;
- membership lifecycle/audit events;
- scheduling and cancelling recurring high-priority notification tasks;
- fan-out to room members with per-recipient eligibility;
- validating read receipts and cancelling outstanding reminder schedules;
- coordinating Google Calendar sync where server-side refresh-token handling is selected;
- rate limiting and abuse detection.

Never trust a client-supplied `role`, `memberCount`, `readBy`, or `isHost` field without server-side validation.

## 7. Calendar OAuth design choice
Two patterns are possible:
1. Client-side Google OAuth with least-privilege Calendar scopes and direct Calendar API access. Simpler initial architecture, but token handling and background sync need careful secure storage and may be limited when app is not active.
2. Backend-mediated sync with refresh tokens stored encrypted in a managed secret/data store. Better for scheduled background sync but increases security and compliance responsibilities.

Research current Google OAuth policies and supported mobile flows before choosing. Do not put a Google client secret in the APK. Prefer minimal scopes and request calendar access only when the user enables sync.

## 8. Firebase vs alternatives
| Concern | Firebase | Supabase |
|---|---|---|
| Google auth | Firebase Auth integration | Supabase Auth supports Google OAuth |
| Realtime | Firestore listeners | Postgres changes/realtime |
| Data model | Document/collection | Relational SQL |
| Authorization | Firestore Security Rules + backend | Postgres RLS |
| Push | FCM integrates naturally but still requires app logic | Usually integrate FCM/third-party push yourself |
| Scheduled backend work | Cloud Functions/Cloud Scheduler/Cloud Tasks | Edge Functions + external scheduling |
| Relational queries | Less natural; denormalize | Strong |
| Vendor portability | More proprietary | Postgres portability advantage |
| MVP complexity | Often lower for Firebase-centric mobile apps | SQL/RLS can be powerful but needs careful setup |

Decision: start with Firebase for the first Android MVP unless SQL-first data/reporting or portability becomes a primary requirement. Revisit after a short proof of concept for room membership, read receipts, and calendar sync.

## 9. AI-assisted development workflow
Given an existing Claude Code subscription:
- Use Claude Code as the primary repository-aware coding agent.
- Keep `CLAUDE.md` concise and point it to the detailed docs.
- Use small, testable vertical-slice tasks rather than asking an agent to generate the entire production app in one prompt.
- Use Android Studio for emulator/device management, Logcat, Gradle, and native Kotlin debugging.
- Optionally use Cursor or VS Code as the editor; avoid paying for multiple overlapping agents until a real gap appears.
- Use Gemini/Android Studio assistance as a supplementary tool for Android-specific issues, after verifying generated code.
- Prompt-to-app tools can produce prototypes, but should not be the source of truth for Calendar OAuth, alarm behavior, security rules, or production architecture.

Suggested sequence:
1. Claude Code scaffolds project and architecture.
2. Human reviews architecture and security boundaries.
3. Claude implements one feature at a time with tests.
4. Android Studio validates native Android behavior on emulator and real devices.
5. CI runs formatting, static analysis, unit tests, and build.
6. Human tests permissions, lock screen, silent/DND, battery saver, and OEM behavior on real devices.

## 10. Environments and operations
Use separate Firebase projects for development, staging, and production. Configure Android application IDs per environment if needed. Use CI secrets for deployment. Add crash reporting and performance monitoring only after privacy review. Create backups and a tested restore process before launch.
