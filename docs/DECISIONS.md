# Decisions and Project Memory

Living log of decisions made while building, and the current state of the codebase. Update it whenever a decision is made or a milestone changes. Open product questions stay in `DEVELOPMENT_ROADMAP.md` §6.

## 1. Current state

| Milestone | Status |
|---|---|
| M1 Foundation and auth | Done with a **demo** auth stand-in. Real Firebase/Google sign-in is not wired. |
| M2 Personal events | Done. Occasions (yearly) and Events/Tasks, with CRUD, validation, next-occurrence and local persistence. |
| M3-M7 | Not started. |

Not yet implemented, though the docs describe them: Firebase (Auth, Firestore, Functions, FCM), rooms, notifications and reminders, Google Calendar sync, messages, CI, Firestore rules.

## 2. Decisions made

Each decision is dated 2026-12-06 and was approved by the product owner unless marked *(default)*.

| # | Decision | Why / consequence |
|---|---|---|
| D1 | Scope of the first build is M1 + M2. | Rooms, notifications, sync and messages each need their own open decisions resolved. |
| D2 | State management is **Riverpod** (`flutter_riverpod`) and navigation is **go_router**. | Recommended in `ARCHITECTURE.md` §4. Gives DI by provider overrides, so tests swap fakes in. |
| D3 | No Firebase yet. Everything sits behind interfaces with local implementations. | No Firebase project exists. `AuthRepository` has a `DemoAuthRepository`. `EventRepository` has a local, `shared_preferences`-backed implementation. A Firebase implementation replaces them in `app/providers.dart` without touching UI or domain code. |
| D4 | Events use the minimal field set and **yearly-only recurrence**. | Open decisions #3 and #4 in `REQUIREMENTS.md`. The model leaves room for more rules (`RecurrenceFrequency` enum). |
| D5 | Personal events are stored locally under `events_v1_<uid>` as JSON in the schema's field names. | Survives restarts offline. The JSON shape matches `DATABASE_SCHEMA.md`, so Firestore can reuse the mapper. |
| D6 | Deleting an event is a **soft delete** (`deletedAt` tombstone). | Needed later for sync reconciliation (`GOOGLE_CALENDAR_SYNC.md` §6). Reads hide tombstones. |
| D7 | Android `applicationId` is the placeholder `com.usync.usync`. *(default)* | It must be changed **before** registering the app in Firebase, because it has to match `google-services.json`. |
| D8 | `minSdk` is 24, as required by `CLAUDE.md`. | Set in `android/app/build.gradle`. |

## 3. Behavior defaults chosen (need product-owner confirmation)

These were implemented because the code needed some behavior. None touches sync, notification delivery, or shared data. Please confirm or change them.

- **Occasions always repeat yearly and events never repeat.** The category decides it. The user does not pick a recurrence.
- **Feb 29 occasions** fall on **Feb 28** in non-leap years.
- **Category cannot be changed when editing** an event. It is chosen at creation only.
- **No end time.** `FR-EVT-04` lists no end field, so only a start is stored. Add it with calendar sync (M5).
- **Occasions may be all-day or timed.** All-day is the default for occasions. Events default to timed.
- **Timed events** store UTC plus the IANA zone captured from the device at creation. The zone is shown but not editable.
- **Past events** stay visible under a "Past" heading on the Events & Tasks tab. There is no completion state yet.
- **Title limit is 120 characters** and **description limit is 1000.** These are the only limits invented.
- **Priority is saved but does nothing yet.** The form says so. Reminder delivery arrives in M4.

## 4. Conventions

- Layers per feature: `domain` (entities, interfaces, use cases, no Flutter UI), `data` (storage, mappers, repository implementations), `presentation` (screens, providers, widgets).
- `app/providers.dart` is the composition root. Platform-bound values (`SharedPreferences`, time zone service) are overridden in `main()`; tests override any provider with a fake.
- Reusable UI lives in `lib/shared/widgets/` (`AppCard`, `AppButton`, `AppBadge`, `EmptyState`, `ErrorState`, `LoadingView`, `AsyncValueView`, `PickerField`, `InfoBanner`, `SectionHeader`, `showConfirmDialog`). Check there before writing a new widget; add new generic widgets there and export them from `widgets.dart`.
- Widgets never call storage directly. They use providers, which use repositories and use cases.
- Loggers get event names and error types only, never titles, descriptions, tokens or messages.
- Comments are kept short. Code and names should carry the meaning.
- Dates: all-day items use `CalendarDate` (no zone). Timed items store UTC plus an IANA zone id. `WallTime` is a clock reading with no zone.

## 5. Dependencies

Constrained with caret ranges. Resolved versions are in `pubspec.lock`. Checked on 2026-12-06 for API 24 support, license, and native code.

| Package | Why | Native code | Android minSdk | License |
|---|---|---|---|---|
| `flutter_riverpod` | State management and DI | No | n/a | MIT |
| `go_router` | Navigation and auth redirects (Flutter team package) | No | n/a | BSD-3 |
| `shared_preferences` | Local persistence of personal events | Yes | 19 | BSD-3 |
| `timezone` | IANA time zone rules for DST-correct recurrence | No | n/a | BSD-2 |
| `flutter_timezone` | Reads the device IANA zone id | Yes | 21 | Apache-2.0 |

`flutter_timezone` declares `compileSdk 35`. See the toolchain note below.

## 6. Toolchain notes

- The app was built on Flutter 3.22.2. By 2026-12-07 the installed Flutter is **3.50.2**; the owner upgraded it. The code was fixed for it (`CardTheme` became `CardThemeData`, `withOpacity` became `withValues`) and all tests pass. `pubspec.yaml` still declares the old minimum SDK (`>=3.4.3`), but the code now needs Flutter 3.27 or newer.
- Flutter 3.50 deprecates `package:flutter/material.dart` in favor of `package:material_ui/material_ui.dart`. This shows as `deprecated_member_use` hints, not errors. Migrating means adding a dependency, so it is left for the owner to approve.
- On 2026-12-07 the Android Gradle files were regenerated from the Flutter 3.50.2 template (Gradle 9.5.0, Android Gradle Plugin 9.3.1, Kotlin 2.4.20, `.kts` build files). The old 3.22 files failed with `:gradle:compileKotlin ... Language version 1.4 is no longer supported`. Our customisations were kept: `minSdk = 24` and the "USync" app label. `applicationId` is still `com.usync.usync`. The debug APK builds. That build installed Android SDK Platform 36, Build-Tools 36 and NDK r28c automatically.
- `targetSdk` and `compileSdk` come from the Flutter 3.50 defaults (`flutter.targetSdkVersion`). Check the value against the current Google Play requirement before release.
- Build warning: `flutter_timezone` and `shared_preferences_android` still apply the Kotlin Gradle Plugin, which "future versions of Flutter will fail to build". Watch for plugin updates that support Built-in Kotlin.
- The `java` on `PATH` is 1.8. Flutter's JDK is set to JDK 17 with `flutter config --jdk-dir "C:\Program Files\Java\jdk-17.0.11+9"` (done 2026-12-07). Before that it used Android Studio's bundled JDK (21, then 25), which the old Gradle 7.6 could not run on. The new Gradle 9.5 setup needs JDK 17 or newer. The debug build succeeded (2026-12-06) with Gradle pinned to JDK 17, without changing any config files:
  `JAVA_HOME=<jdk17>` and `GRADLE_OPTS="-Dorg.gradle.java.home=<jdk17>"`, then `flutter build apk --debug`. On this machine JDK 17 is at `C:\Program Files\Java\jdk-17.0.11+9`. Alternatively run `flutter config --jdk-dir <jdk17>`.
- `flutter_timezone` warns that it wants `compileSdk 35`. The build installed Android SDK Platform 35 automatically and then succeeded. The app's own `compileSdk` is still the Flutter default (34). Raising it, along with `targetSdk`, belongs with the Flutter upgrade.

## 7. Known limitations

- The sign-in is a demo stand-in with no real identity. Events are stored on the device only.
- The profile is not persisted to a backend (`FR-AUTH-02` needs Firestore).
- "Today" and "in N days" are computed when the list is built. They do not tick over at midnight while the app stays open.
- Malformed stored records are skipped (and counted in a log line) rather than repaired.
- No account deletion or export (`FR-AUTH-05`).
- No CI yet.
