# Decisions and Project Memory

Living log of what was built, decisions made, and the current state of the codebase. Update it whenever a decision is made or a milestone changes. Open product questions stay in `DEVELOPMENT_ROADMAP.md` §6.

## 1. Current state (2026-12-14)

| Milestone | Status |
|---|---|
| M1 Foundation and auth | Done and confirmed on a physical phone (Realme RMX3853): Google sign-in works and creates the `users/{uid}` profile in Firestore. Falls back to a local demo mode when Firebase is not configured. |
| M2 Personal events | Code complete. Occasions (yearly) and Events/Tasks: create, edit, soft delete, validation, next occurrence, stored in Firestore (or locally in demo mode). Creating an event writes it to `users/{uid}/personalEvents` (confirmed by the owner). Edit, delete, restart persistence and offline behavior have not been checked on the device yet. |
| M3 Rooms and membership | Code complete in the app and the backend, functions deployed 2026-12-21; **create and join confirmed on a device 2026-12-22** (other room actions not yet reported). Create room, invitation codes, join, leave, remove member, transfer host, 6-member cap, several rooms per user. Needs the Cloud Functions deployed (Blaze plan) before it works against Firebase; in demo mode it runs on a local copy of the rules. |
| M4 Notifications | Part 1 done 2026-12-23: Normal and High reminders for personal events. Part 2 (Very High full-screen alarm) built 2026-12-23. **Owner confirmed 2026-12-23: the Very High alarm works with the phone locked and the app removed from the background, and email/password sign-in works.** High repeats, Done and the stop after five also confirmed. Not yet tested: alarm timeout, silent mode, reboot. |
| M6 Messages | Built 2026-12-23, **not yet deployed or tried on a device.** One chat per room, Normal/High, read receipts, push notifications. |
| M5 Calendar sync | Built 2026-12-26 and tested against a pretend calendar. **Not yet tried against Google**; needs the console setup in `GOOGLE_CALENDAR_SYNC.md` §12. |
| M7 | Not started. |

Verification status:

| Check | Result |
|---|---|
| `dart format` | Clean |
| `flutter analyze` | No errors or warnings. Only `deprecated_member_use` hints for `package:flutter/material.dart` (see §7). |
| `flutter test` | 85 tests pass (Flutter 3.50.2): 60 earlier, plus 16 on the room rules (cap, invites, host rules) and 9 on the room screens |
| Debug APK with rooms | Built successfully on 2026-12-14 with `cloud_functions` added (about 6 minutes). Same Kotlin Gradle Plugin warning only. |
| Cloud Functions build | `npm run build` (TypeScript 7, strict) compiles with no errors. The functions have **no automated tests** (D17); only the token helpers were checked once by hand. |
| Cloud Functions deployed | **Yes (2026-12-21, reported by the owner).** A new project needs: `FUNCTIONS_DISCOVERY_TIMEOUT=60` (slow module load); **Cloud Build Service Account** and **Cloud Datastore User** roles on `<project-number>-compute@developer.gserviceaccount.com` (builds; Firestore access at runtime); a lockfile with only public registry URLs. If a first deploy fails part-way, delete the functions and deploy again, otherwise they are not publicly invokable and the app reports "Sign in to continue". |
| Updated Firestore rules (rooms) | **Not published yet.** The rules in the repo now include rooms; the ones in the console are the older version. |
| Debug APK | Built successfully on 2026-12-11 with the Firebase plugins and the Google services Gradle plugin (about 8 minutes). Only the known Kotlin Gradle Plugin warning appeared. |
| Security tests for Firestore rules | **None.** The owner chose not to add automated rules tests (see D17). The rules in `firestore.rules` are untested. |
| Firestore rules deployed | **Yes.** The owner pasted `firestore.rules` into the Firebase console (Firestore > Rules) and published them. Profile and event writes are accepted, so the rules are not rejecting valid data. |
| Google sign-in on a device | **Works** (owner confirmed on a phone, 2026-12-14). |
| Event created on the device | **Saved in Firestore** under `users/{uid}/personalEvents` (owner confirmed in the console). |
| Edit, delete, restart, offline on the device | **Not checked yet.** |

## 2. Work log

**2026-12-06**
- Read the nine spec documents. Product owner chose: M1 + M2 scope, Riverpod + go_router, no Firebase yet (interfaces + fakes), minimal events with yearly recurrence only.
- Scaffolded the Flutter Android project (`com.usync.usync`, `minSdk` 24) and the layered structure under `lib/`.
- Built core utilities (errors, logging, clock, IDs, `CalendarDate`/`WallTime`, IANA time zones), the shared widgets, theme, router, demo auth, and the events feature end to end.
- Wrote 55 tests (domain, data, widget flows, shared widgets). Format and analyze clean.
- Debug APK built only after pinning Gradle to JDK 17 (the PATH `java` is 1.8).

**2026-12-07**
- Restored `usync.iml`, which had been deleted during cleanup. `.idea/modules.xml` still referenced it, which broke the Android Studio module.
- Explained why Android Studio showed "not applicable for the main.dart configuration": no Android device or emulator was running, and the project is Android-only.
- Android Studio updated and now bundles Java 25, which Gradle 7.6 cannot run on. Fix: `flutter config --jdk-dir` pointing at JDK 17.
- Flutter was upgraded by the owner from 3.22.2 to 3.50.2. Fixed `CardTheme` to `CardThemeData` and `withOpacity` to `withValues`.
- The old Android Gradle files (generated by Flutter 3.22) failed to build. Regenerated them from the 3.50.2 template: Gradle 9.5.0, Android Gradle Plugin 9.3.1, Kotlin 2.4.20, `.kts` files. Kept `minSdk = 24` and the "USync" label. Debug APK built (about 20 minutes the first time). The build auto-installed Android SDK Platform 36, Build-Tools 36 and NDK r28c.

**2026-12-11**
- Product owner created Firebase project `usync-bf679`, registered the Android app `com.usync.usync`, added the debug SHA-1/SHA-256, enabled Google sign-in, and created Firestore (Standard edition, production mode, region Delhi per the owner's recollection).
- Placed `google-services.json` in `android/app/` (git-ignored). The final file contains the Android OAuth client and web client IDs.
- Added `firebase_core`, `firebase_auth`, `cloud_firestore`, `google_sign_in` and the Google services Gradle plugin (4.6.0).
- Added `FirebaseAuthRepository`, `FirestoreUserProfileRepository`, `FirestoreEventRepository`, `FirestoreEventCodec`, and `app/firebase_overrides.dart`. `main()` uses them when Firebase initialises, else demo mode.
- Wrote `firestore.rules`, `firebase.json` and `firestore.indexes.json`.
- Added codec tests (60 Flutter tests in total).
- Drafted Node-based emulator tests for the rules in `firebase-tests/`. The npm install failed once (the private npm registry reset the connection). The owner then decided against Node tooling, so the folder, its `.gitignore` entry and the half-finished install were deleted. No Node dependency remains in the repository.
- Rebuilt the debug APK with the Firebase plugins (built successfully).

**2026-12-14**
- Owner published the Firestore rules by pasting `firestore.rules` into the console.
- Owner ran the app on a physical phone: Google sign-in works and a new document appeared in `users`.
- Owner created an event. It did not appear in Google Calendar, which is expected (calendar sync is M5 and not built). At first it also seemed missing from Firestore; it was there, in the `personalEvents` subcollection under the user document, which the console shows only after clicking the user.
- Phone logs could not be read with `adb logcat`: the phone does not expose the app's log lines. Use the Android Studio Run panel instead.
- Owner confirmed the personal-events layout (`users/{uid}/personalEvents`) stays as is.
- **M3 rooms started.** Owner decisions: Cloud Functions in TypeScript (D18), multi-use 7-day revocable invitations (D19), host must transfer before leaving (D20), members see name and photo only (D21).
- Backend: `functions/` with `createRoom`, `createInvite`, `revokeInvite`, `previewInvite`, `joinRoom`, `leaveRoom`, `removeRoomMember`, `transferHost`. Capacity, invitation and membership change in one Firestore transaction. Compiles cleanly.
- `firestore.rules` extended: rooms, members, invitations are readable only by active members (invitations by the host); no client writes to rooms; users read their own `roomMemberships`.
- App: Rooms tab (list, create, join with preview, details with members, host controls for invitations, remove member, make host, leave). `RoomActions` and `RoomRepository` interfaces with Firebase implementations and an in-memory implementation for demo mode and tests. `cloud_functions` added.
- `AuthRepository` gained `currentUser`. `UserAvatar` added to the shared widgets and reused in Settings.
- Installing the functions dependencies needed `npm install --engine-strict=false`: the local Node is 24, the deployed runtime is Node 22, and the npm setup enforces engine versions.

## 3. Decisions made

Approved by the product owner unless marked *(default)*.

| # | Decision | Why / consequence |
|---|---|---|
| D1 | First build scope was M1 + M2. | Rooms, notifications, sync and messages each need open decisions resolved first. |
| D2 | **Riverpod** (`flutter_riverpod`) for state and DI, **go_router** for navigation. | Recommended in `ARCHITECTURE.md` §4. Provider overrides let tests swap in fakes. |
| D3 | Everything sits behind interfaces with local/demo implementations first. *Superseded in part by D9-D11: the Firebase implementations now exist and are used when configured.* | The local `EventRepositoryImpl` and `DemoAuthRepository` remain as the fallback and as test doubles. |
| D4 | Events use the minimal field set and **yearly-only recurrence**. | Open decisions #3 and #4. The model leaves room for more rules (`RecurrenceFrequency`). |
| D5 | Local storage key is `events_v1_<uid>` with JSON in the schema's field names. | Demo mode survives restarts. The JSON shape is reused by the Firestore codec. |
| D6 | Deleting an event is a **soft delete** (`deletedAt` tombstone). | Needed later for sync reconciliation. Reads hide tombstones. |
| D7 | Android `applicationId` is `com.usync.usync`. *(default)* | Was a placeholder; it is now the registered Firebase package name. Changing it later means re-registering the app and replacing `google-services.json`. |
| D8 | `minSdk` is 24, as required by `CLAUDE.md`. | Set in `android/app/build.gradle.kts`. |
| D9 | Firebase project `usync-bf679`, Firestore Standard edition, Native mode, production mode. | Region should be confirmed in Project settings (Default GCP resource location). It cannot be changed later. |
| D10 | Firebase is initialised from `android/app/google-services.json` through the Google services Gradle plugin. No `firebase_options.dart`. | Keeps the API key out of Dart sources. The JSON is git-ignored; each developer downloads their own. |
| D11 | `main()` swaps in the Firebase repositories only if `Firebase.initializeApp()` succeeds; otherwise it logs and runs demo mode. | The app still runs without config. The welcome screen shows the demo notice only in demo mode. |
| D12 | Personal events live at `users/{uid}/personalEvents/{eventId}` with `Timestamp` fields. The profile at `users/{uid}` holds `displayName`, `email`, `photoUrl`, `createdAt`, `updatedAt`. | Matches `DATABASE_SCHEMA.md`. The profile is readable only by its owner, so emails are not exposed to others. Open decision #12 (room members seeing emails) is still open. |
| D13 | A Firestore write not confirmed within 5 seconds is treated as queued offline. | Firestore completes writes only on server confirmation, which never comes while offline. A write the server rejects later is only logged (see §9). |
| D14 | The rules forbid hard deletes. | Same reason as D6. |
| D15 | Events saved in demo mode are **not** migrated to Firestore. | They belong to the demo user id, which has no relation to a Google account. |
| D16 | Gradle files follow the Flutter 3.50.2 template (Gradle 9.5, AGP 9.3.1, Kotlin 2.4.20, `.kts`). | Needed because the 3.22 files cannot build with Flutter 3.50. |
| D17 | **No automated security tests for the Firestore rules, and no Node/npm tooling in this repository.** Owner decision, 2026-12-11. | This is a known gap against `CLAUDE.md` (Definition of Done: "authorization and privacy behavior are tested"), `DATABASE_SCHEMA.md` §4 and `REQUIREMENTS.md` §8 ("Security tests prove non-members cannot access room data"). Consequence: a rules mistake would not be caught before release, and it matters most from M3 (rooms) onward. The gap must be revisited before shared data (rooms) is built and before any release. **Rooms are now built without those tests**, so the Cloud Functions and the room rules are unverified beyond a successful compile. |
| D18 | Rooms are built on **Cloud Functions in TypeScript** (`functions/`, Node 22 runtime, region `asia-south1`). The app never writes room data; Firestore rules deny all client writes to `rooms/**` and `users/*/roomMemberships/**`. | Owner decision, 2026-12-14. Needed for the atomic 6-member cap, hashed tokens and host-only actions. Requires the Blaze plan, the Firebase CLI and a deploy (§8). Node tooling lives only inside `functions/`. |
| D19 | Invitation tokens are **multi-use, expire after 7 days, and the host can cancel them.** Only a SHA-256 hash of the secret is stored. The raw token (`<roomId>.<inviteId>.<secret>`, 64 characters) is returned once. | Owner decision (open decision #11 resolved). The 6-member cap still applies. More than 10 failed attempts in 10 minutes by one user is rate-limited. |
| D20 | **The host must transfer hosting before leaving.** If the host is the only member, leaving closes (archives) the room. | Owner decision (open decision #10 resolved). |
| D21 | Members see each other's **name and photo only.** Emails are never copied into room data. | Owner decision (open decision #12 resolved). Name and photo come from the Google sign-in token at join time and are not refreshed afterwards. |
| D22 | A per-user index `users/{uid}/roomMemberships/{roomId}`, written only by the functions, lists a user's active rooms. | One simple query and simple rules for the rooms list. |
| D23 | Membership changes are written to `rooms/{roomId}/audit` (ids and timestamps only). Clients cannot read it. | FR-ROOM-09. No screen shows it yet. |
| D24 | Demo mode and tests use `InMemoryRoomService`, a local copy of the backend rules. | A test double and demo aid, not a security boundary. It must be kept in step with `functions/` by hand. |

## 4. Behavior defaults chosen (need product-owner confirmation)

Implemented because the code needed some behavior. None touches sync, notification delivery, or shared data. Please confirm or change them.

- **Occasions always repeat yearly and events never repeat.** The category decides it.
- **Feb 29 occasions** fall on **Feb 28** in non-leap years.
- **Category cannot be changed when editing** an event.
- **No end time.** `FR-EVT-04` lists no end field. Add it with calendar sync (M5).
- **Occasions may be all-day or timed.** All-day is the default for occasions; events default to timed.
- **Timed events** store UTC plus the IANA zone captured from the device at creation. The zone is shown but not editable.
- **Past events** stay visible under a "Past" heading. There is no completion state yet.
- **Title limit 120 characters, description limit 1000.** The only limits invented. Enforced in the app and in the Firestore rules.
- **Priority is saved but does nothing yet.** The form says so. Reminder delivery arrives in M4.
- **Room names are 1 to 60 characters.** Chosen by me; the spec only says "length limit to be selected".
- **A removed member can rejoin only with an invitation created after their removal.** An older code that still works for everyone else is refused for them. A member who left on their own can rejoin with any valid code.
- **No limit** on how many rooms a person creates or joins, or on how many invitation codes a host creates.
- **An archived room** (the last member left) is kept, not deleted, and its invitations stop working.
- **The host sees a list of active invitation codes** (expiry and use count, never the code itself) and can cancel them.
- **Failed invitation attempts are limited** to 10 per 10 minutes per user.
- **Room events and messages are not part of M3.** Shared events and chat come with their own milestones.

## Reminder decisions (owner, 2026-12-23)

- A High reminder stops only when **Done** is pressed (notification button or event screen).
- Otherwise it stops after **10 minutes** (notifications at 0, 2, 4, 6, 8).
- Very High: **hold to dismiss**; rings up to 2 minutes, then leaves a missed-reminder notification (part 2).
- Reminders fire at the start time; all-day items and occasions at **9 AM** device time. No per-event setting.

Implementation choices (please confirm):

- `flutter_local_notifications` ^20.1.0 (BSD-3, API 21+; newer majors need a newer `timezone`). Needs core library desugaring.
- Reminders are scheduled on the device; no server involved. High uses alarm-clock mode so Doze cannot stretch the 2-minute gap (shows an alarm icon).
- Exact timing uses `SCHEDULE_EXACT_ALARM`, asked only when a High event is saved; without it reminders may be late.
- Very High: an ongoing alarm notification with a full-screen intent and looping alarm sound, plus a "Missed reminder" notification 2 minutes later unless dismissed. Hold the button for 2 seconds to dismiss.
- A small Kotlin addition (`MainActivity`) shows the app over the lock screen only while an alarm is open. The alarm screen shows the event title there. On a cold start another screen may appear briefly before the alarm.
- A global "Very High alarms" switch in Settings; when off, Very High reminds like High.
- `USE_FULL_SCREEN_INTENT`: Google Play limits this to alarm and calling apps. **Play eligibility must be reviewed before release.**
- Only the next occurrence of a yearly event is scheduled; opening the app schedules the following one. At most 100 pending.
- Signing out cancels all reminders. The title is shown on the notification, hidden on a secure lock screen (private visibility).

## Email sign-in (owner request, 2026-12-23)

- Email and password alongside Google; Google is a round icon button (a letter "G" placeholder, not the official logo).
- Needs the **Email/Password** provider enabled in Firebase Authentication.
- A name is asked at registration (rooms show it). Password reset by email. Minimum 6 characters (Firebase default).
- Email addresses are **not verified**. Firebase may let a later Google sign-in with the same address replace the password.

## Branding (owner-supplied logo, 2026-12-23)

- Brand colour `#2242B0` (`app_colors.dart`), replacing the terracotta theme.
- The symbol is used for the launcher icon (adaptive and legacy), splash, notification icon and sign-in screen (`AppLogo`). Images were generated from the supplied 1024 px artwork; a vector (SVG) original would be sharper.

## New logo (owner request, 2026-12-27)

Replaces the owner-supplied blue logo above.

- A "U" whose right stem is an "i" (you + I); the dot doubles as a reminder badge. Teal `#0B5B70` with aqua, from the design system.
- Vector originals and 4096 px exports are in `design/logo/` (not bundled in the app). The Android images and `assets/brand/logo_mark.png` are generated from them.
- The launcher icon background is now teal (`ic_launcher_background`), not white. The splash background stays white.
- Not checked against existing trademarks.

## UI changes (owner request, 2026-12-23)

- Create room, join with code, and the event/occasion form (new and edit) are dialogs, not screens.
- Event form: Details / When / Priority groups, priority as tiles, Save fixed at the bottom.
- Messages are toasts (`AppToast`), not snack bars. No package added.
- Event tiles: date block, title, one detail line; no badge pills; priority shown only for High and Very High. Lists grouped Today / Tomorrow / This week / Later.
- Time is chosen on a scroll wheel (date keeps the calendar).
- Settings sections are accordions; Sign out stays visible.

## Messages (M6, owner approved 2026-12-23)

- One chat per room. High repeats every 2 minutes until read, 10 minutes at most. Notifications show only the sender's name. Tapping your own message shows who read it and when.

Implementation choices (please confirm):

- **New members do not see messages sent before they joined** (`participantUids`).
- Sending and read marks go through Cloud Functions (`sendRoomMessage`, `markMessagesRead`). 1000 characters, 30 messages a minute.
- Read receipts are a per-recipient `readBy` map on the message, not the subcollection in `DATABASE_SCHEMA.md`: at most 5 recipients, far fewer reads.
- High repeats are scheduled **on the receiving phone** when the push arrives, not by a server task queue as the spec proposed. No push received means no repeats. Reading on another device cancels them by a second push.
- "Read" means the chat is open in the foreground with the message loaded on screen's list.
- Push tokens: `users/{uid}/devices/{token}`, removed on sign out. New dependency: `firebase_messaging` (BSD-3, API 24).
- The chat shows the latest 100 messages. No editing, deleting or unread badge yet.
- Deploy: `firebase deploy --only firestore,functions`; the compute service account also needs **Firebase Cloud Messaging API Admin**.

## Design system (owner request, 2026-12-23)

The app follows the owner's "USync design system" artifact: https://claude.ai/artifact/AWNP9RZUjhkmsWkWveATjm (version 1798030550-4404). It replaces the logo-blue theme.

- Applied: colour tokens for light and dark, type scale in Hanken Grotesk, spacing and radius, priority bars (`PriorityMark`), segmented `PriorityPicker`, rows on one surface (`ListGroup`), event date tiles, message bubbles, permission wording, "Create ..." button labels.
- New dependency: `google_fonts` 8.2.1, pinned (BSD-3). 9.x is built on `material_ui` and does not fit the app theme; 6.3.0 does not compile on Flutter 3.50. The font is downloaded on first use and cached; until then the system font shows. Bundle the files if it must work offline from the first launch.
- Differences kept on purpose: events still open in a dialog (the system says full screen). The logo was blue until 2026-12-27; see "New logo".
- **Not built, because these are features the app does not have:** Today tab, notifications screen and bell, search, tasks with checkboxes and Done, place and "Remind me" fields, priority for occasions, room last message and unread counts.

## Owner requests (2026-12-25)

- **Light/dark:** Settings > Appearance: Phone (default), Light or Dark, saved on the phone.
- **Invitation code:** 8 characters (no 0, O, 1, I), case, spaces and dashes ignored. Replaces the long token. Only its SHA-256 is stored, as `inviteCodes/{hash}`. 32^8 (about 10^12) codes; guessing is limited to 10 failures per account per 10 minutes. That limit is per account and not atomic, so it slows guessing rather than preventing it; consider App Check before release. **Codes made before the redeploy stop working.**
- **Dialogs:** Cancel and the main button sit side by side. After a code is found the field is replaced by the room.
- **Rooms:** tapping a room opens its chat; the title or info button opens members, codes and leave.
- **Calendar:** first tab of the home screen. Dots: priority colour, or the main colour for occasions. Create on this tab starts on the chosen day.
- **Home-screen widget:** month with dots and the next events (native Android, no new package). Shows event titles on the home screen; cleared on sign out. Follows the phone's light/dark setting, not the in-app choice. Refreshes when the app runs and every 30 minutes; events changed on another device appear after the app is next opened.
- Widget colours are copied to `res/values*/widget_colors.xml`, the one exception to "colours live in app_colors".
- **Shared room events: last**, after the other remaining work.

## Room info, chat and back button (owner request, 2026-12-26)

- Room info: member count card with a six-segment bar; invite is an icon at the top right (host only); Leave room and Sign out are red outlined buttons fixed at the bottom.
- **Seeing a code again (owner choice):** the phone that made a code keeps it (`PrefsInviteCodeStore`, cleared on sign out). The server still stores only the hash, so other phones show "Made on another phone".
- Chat looks like WhatsApp: own doodle wallpaper drawn in code, tailed bubbles, time and ticks inside, day chips, rounded composer. App colours are kept. Ticks: one = sent, two = read by some, two coloured = read by everyone. There is no "delivered" state.
- High priority is a switch inside the message field (the design system's segmented picker above the field is no longer used in chat).
- Back on a main tab or the sign-in screen needs two presses within 2.5 seconds.

- 2026-12-26: Create room and Join with code moved from the bottom of the Rooms tab to a three-dot menu at its top right.

## Google Calendar sync (M5, owner approved 2026-12-26)

Owner accepted these: the user picks one calendar; copies go both ways (events and occasions); window is 1 month back and 12 ahead; newest change wins; deleting on one side deletes on the other; Google events arrive as Normal priority; sync runs when the app opens (at most every 5 minutes) and from "Sync now".

Defaults chosen while building:

- **On the phone only.** No server, no stored tokens, no Firestore rules change. The connection and a fingerprint per synced event are kept in app storage.
- Scopes: `calendar.events` and `calendar.calendarlist.readonly`. Only calendars the account can write to are offered.
- Each sync reads the whole window instead of using Google's sync tokens, which cannot be limited to a date range. Simple, and enough for a personal calendar.
- No duplicates: a USync event is inserted with an id made from its own id; a Google event is saved as `gcal_<google id>`. A second phone or a reinstall finds the same pairs.
- Only title, description and time are synced. Priority and category stay in USync.
- A conflict is when both sides changed those values since the last sync; a priority change alone does not count. A deletion beats an edit.
- Occasions become one yearly Google series. Repeating Google events arrive as separate dated events.
- Disconnect revokes access and deletes nothing on either side. Changing calendar leaves the old copies where they are.
- **Changed (owner, 2026-12-27):** sync also runs straight after an event or occasion is saved or deleted in the app. A sync button sits at the top right of Events while a calendar is connected. Marking a task done is not synced.
- A change made while a sync is running makes it run once more. After a failed sync, the next time the app is opened tries again without waiting 5 minutes.

## Task completion and two widgets (owner request, 2026-12-26)

- A task (not an occasion) can be marked done at any time, from its row, its details screen or the next-task widget. It can be undone. A done task has no reminders.
- Stored as `completedAt` on the event, written only once done. **The new `firestore.rules` must be published**, or marking done is refused.
- Changing a done task's date or time, in USync or Google, makes it not done. Completion is not sent to Google Calendar.
- Widgets: **USync next task** (earliest unfinished task from today, with priority and Done) and **USync calendar** (larger month; events listed only if the widget is very tall).
- Widget Done opens the app, which saves it and cancels the reminders. Doing it without opening the app would need a background service; not built.
- Done on a High reminder notification still only stops that reminder (unchanged; open question).
- Another phone on the same account may still ring until USync is opened on it.

## About and account deletion (M7, owner approved 2026-12-26)

- Settings > About USync: version, contact, privacy policy, terms, licences, Delete account.
- Deleting (`deleteAccount` function, immediate): events, profile, device tokens and sign-in; their messages in every room and their name in others' read lists; their membership entries. A hosted room passes to the longest-standing active member; a room with nobody else is deleted. Google Calendar events stay. Audit entries (ids only) stay.
- Public developer name and contact email (owner, 2026-12-27) are in `lib/core/config/app_info.dart` and the pages in `hosting/`; change both together.
- Web pages on Firebase Hosting (`hosting/`): privacy, terms, delete-account. **Drafts: not legal advice; the owner reviews them before release.** The privacy draft says the app is not directed at children under 18 (to confirm).
- New packages: `url_launcher` 6.3 (flutter.dev, BSD-3, native) and `package_info_plus` 10.2 (BSD-3, native), for links and the version.

## Themes (owner approved 2026-12-27)

- Default, Racing, Love, Space, Forest, Ocean, chosen in Settings > Appearance. Light and dark stay separate and work with each.
- Saved on the phone only; not shared with a room, no server changes.
- A theme changes colours and adds a faint wallpaper of Material icons on every screen, stronger in chat. Default is unchanged. No image files.
- Priority and error colours are the same in every theme. Racing's red buttons make a red Very high mark stand out less; its label stays.
- This extends the design system, which defines one look. Home-screen widgets and notifications are not themed.
- All themes are free for now; selling them is M8.

## QA round (owner, 2026-12-27)

**Calendar and events**
- The calendar header has month and year dropdowns (1900 to 2100).
- Events and tasks cannot be created at, or moved to, a past date or time. Occasions can. A past event can still be edited if its time is not changed. Events imported from Google Calendar are not checked.
- A time zone can be chosen per timed event. Times are shown in the phone's zone; the details screen also shows the event's own zone. All-day events and occasions stay on their calendar date everywhere. A change of the phone's zone is picked up when the app restarts.

**Loading and opening**
- One loader (the logo drawing itself) replaces the spinners. The opening animation is drawn in code, lasts 1.6 s, can be tapped away, is removed by a ringing alarm, and is skipped with reduced motion. The system splash is now a plain brand colour.

**Photos** (only if free: they are)
- Stored as 256 px pictures (data URLs, at most 200,000 characters) in Firestore, not Cloud Storage. Written only by `setProfilePhoto` and `setRoomPhoto`. Uses the system photo picker or camera app, so no permission is requested.
- Any active member may change a room's photo. An uploaded profile photo replaces the Google one inside rooms.

**To-do lists**
- New checklists, separate from events and tasks; no dates or reminders. A **Lists** tab holds them.
- Private until the owner shares the list with one room. Every active member then sees it; the owner sets view only or edit, for all and per member (default view only). Only the owner renames, shares or deletes it.
- Written directly by the app; `firestore.rules` enforces access. When the owner leaves or is removed from the room, the list becomes private again. Deleting an account deletes its lists and the items it added to others.
- No list notifications.

**Dependency:** `image_picker` ^1.2 (flutter.dev, Apache-2.0 / BSD-3, native).

## Maintenance switch (owner, 2026-12-28)

- Remote Config parameters `maintenance_mode` (boolean) and `maintenance_message` (string, optional), set in the Firebase console. Off by default.
- On: every screen is replaced by "Down for maintenance", the database is taken offline on the phone, and calendar sync stops. Reminders already scheduled still ring, and a ringing alarm can be dismissed.
- Open apps react within seconds; otherwise on the next open. No database reads are used to check.
- It works only in builds that contain it, and it does not stop requests made by other means. To stop everything, publish deny-all Firestore rules in the console.
- **Dependency:** `firebase_remote_config` ^7.2 (FlutterFire, BSD-3, native).

## Quick add, repeats and to-dos (owner, 2026-12-28)

Owner decisions:

- One add sheet: a title and "Notify me". Notify me opens the schedule sheet (calendar or date wheels, time wheels, Repeat, priority).
- Without Notify me the item is a **to-do with no date**: its own section under Events & Tasks, not on the calendar.
- Repeat: Never, Every day, Every week, Every month, Every year. **Every year makes it an Occasion.**
- Done on a repeating task covers **that time only**; "End series" in the app stops it.
- Description, time zone and All day are under "More options" / "Add description".

Defaults chosen by the implementation (change if wrong):

- Occasions may now have High or Very high priority. Normal behaves as before.
- A month without the chosen day (31st) uses its last day.
- Repeats queued ahead: 14 daily, 8 weekly, 6 monthly, 1 yearly; 200 reminders in total. They are topped up when the app is opened.
- "This time" means today's repeat even if its time has passed, else the next one.
- A repeating task may start today at a time already gone.
- Removing the reminder from a dated item replaces it with a new to-do, so its Google copy is deleted. Items imported from Google keep their date.
- Google Calendar gets the repeat rule; an ended series gets an end date. Undated to-dos are never sent.
- The calendar and next-task widgets list repeating tasks for the next 62 days.
- Done on a notification stops that reminder on this phone only; it does not tick the item in the app (unchanged, still open).

## To-do widget, screen fixes and Android 9 (owner, 2026-12-30)

Owner decisions:

- A third widget, **USync to-dos**: undated to-dos and tasks due today or overdue, a tick on each row, and a **+** that opens the app on a new to-do.
- A tick stays on the home screen. The row goes at once; the account is updated the next time the app is opened.

Defaults chosen by the implementation (change if wrong):

- Rows are ordered: today's tasks, undated to-dos (newest first), then overdue ones (newest first).
- A tick also stops that item's reminder on this phone straight away. Once the tick is saved, marking the item not done in the app brings the reminder back. It does this by calling the receiver inside `flutter_local_notifications` that serves its Done button; check this after upgrading that package.
- Until the app is opened, a ticked item is still open on other phones. There is no undo on the widget; use the app.
- A tick is dropped if the item was rescheduled, finished or deleted before it could be saved.
- A missed repeat, or a past Google event, is not shown as overdue.
- The widget knows 31 repeats of each repeating task, so a daily one disappears if the app is not opened for a month.
- Sheets stay above the navigation bar. All of them open through `showAppSheet`.
- Settings > Reminders has **Send a test reminder** and **Open phone settings for USync**.
- Below Android 13, "Allow" for notifications opens the system settings, as there is no permission dialog.

**Open:** why reminders and chat did not notify on a Redmi Note 5 Pro (Android 9) is not confirmed. No device can be connected to the development laptop. Likely causes are MIUI limits (Autostart, battery saver) and blocked notification channels; the test button is there to narrow it down.

## Cloud Function speed (2026-12-28)

Measured: a warm function answers in about 0.2 s, a cold one in 1.9 to 2.7 s. The code is not the cost, so nothing was changed. Options, not taken: keep one instance always on (billed continuously), or merge the functions into one so that a warm instance serves every action.

## 5. Conventions

- Layers per feature: `domain` (entities, interfaces, use cases), `data` (storage, mappers, repository implementations), `presentation` (screens, providers, widgets).
- `app/providers.dart` is the composition root. `app/firebase_overrides.dart` swaps in the Firebase implementations. Platform-bound values are overridden in `main()`; tests override any provider with a fake.
- Reusable UI lives in `lib/shared/widgets/` (`AppCard`, `AppButton`, `AppBadge`, `EmptyState`, `ErrorState`, `LoadingView`, `AsyncValueView`, `PickerField`, `InfoBanner`, `SectionHeader`, `showConfirmDialog`). Check there first; export new generic widgets from `widgets.dart`.
- Widgets never call storage or Firebase directly. They use providers, which use repositories and use cases.
- Hard-coded colours live only in `lib/app/theme/app_colors.dart`. Widgets use `Theme.of(context).colorScheme`.
- Loggers get event names, error types and fixed error codes only, never titles, descriptions, tokens or messages.
- Comments are short. Names and structure carry the meaning.
- Dates: all-day items use `CalendarDate` (no zone). Timed items store UTC plus an IANA zone id. `WallTime` is a clock reading with no zone.
- Secrets: `google-services.json`, keystores, `.env*` and `node_modules` are git-ignored.

## 6. Dependencies

Caret ranges; resolved versions are in `pubspec.lock`. Checked for API 24 support and license.

| Package | Why | Native | Android minSdk | License |
|---|---|---|---|---|
| `flutter_riverpod` | State management and DI | No | n/a | MIT |
| `go_router` | Navigation and auth redirects | No | n/a | BSD-3 |
| `shared_preferences` | Local storage for demo mode | Yes | 19 | BSD-3 |
| `timezone` | IANA time zone rules for DST-correct recurrence | No | n/a | BSD-2 |
| `flutter_timezone` | Reads the device IANA zone id | Yes | 21 | Apache-2.0 |
| `firebase_core` | Firebase initialisation | Yes | Flutter's `minSdk` (24) | BSD-3 |
| `firebase_auth` | Sign-in with a Google credential | Yes | Flutter's `minSdk` (24) | BSD-3 |
| `cloud_firestore` | App data and offline cache | Yes | Flutter's `minSdk` (24) | BSD-3 |
| `google_sign_in` | Native Google account picker (Credential Manager) | Yes | 24 | BSD-3 |
| `cloud_functions` | Calls the room Cloud Functions | Yes | Flutter's `minSdk` (24) | BSD-3 |
| `google_sign_in_platform_interface` | Calendar consent and tokens for a chosen account (already used by `google_sign_in`) | No | n/a | BSD-3 |
| `http` | Google Calendar REST calls; lighter than `googleapis` | No | n/a | BSD-3 |

`functions/` has its own npm dependencies (not part of the app): `firebase-admin` ^14.6.0, `firebase-functions` ^7.4.0, `typescript` ^7.0.2, `@types/node`. `functions/package-lock.json` must only point at `registry.npmjs.org`: Cloud Build cannot reach a private registry, and a lockfile with private URLs makes `npm install` crash there ("Exit handler never called"). Install with `npm install --engine-strict=false --registry=https://registry.npmjs.org/` and check `grep -c` of your private host in the lockfile is 0 before deploying.

## 7. Toolchain and environment

- **Flutter 3.50.2** (upgraded by the owner on 2026-12-07; it was 3.22.2). `pubspec.yaml` still declares the old minimum SDK (`>=3.4.3`), but the code now needs Flutter 3.27 or newer (`withValues`, `CardThemeData`).
- **Material deprecation:** Flutter 3.50 deprecates `package:flutter/material.dart` in favor of `package:material_ui/material_ui.dart`. This shows as `deprecated_member_use` hints, not errors. Migrating adds a dependency, so it is left for the owner to approve.
- **Java:** the `java` on `PATH` is 1.8, and Android Studio now bundles Java 25. Flutter is pointed at JDK 17 with `flutter config --jdk-dir "C:\Program Files\Java\jdk-17.0.11+9"`. Gradle 9.5 needs JDK 17 or newer. Android Studio's Settings > Gradle page has no "Gradle JDK" field for this project; the Flutter setting is what counts. Restart Android Studio after changing it.
- **Android SDK:** platforms 34, 35, 36, Build-Tools 36 and NDK r28c are installed (the last three were added automatically by builds). An emulator, `Pixel_3a_API_34`, exists.
- **`targetSdk` / `compileSdk`** come from the Flutter 3.50 defaults. Check them against the current Google Play requirement before release.
- **Build warning:** `flutter_timezone` and `shared_preferences_android` still apply the Kotlin Gradle Plugin; "future versions of Flutter will fail to build". Watch for plugin updates that support Built-in Kotlin.
- Python is not installed on this machine. Node 24 is.
- `functions/` uses TypeScript 7, which removed the old `node10` module resolution; `tsconfig.json` uses `nodenext`. The deployed runtime is Node 22 (`engines.node`), the local Node is 24, so local installs use `npm install --engine-strict=false`.
- The Firebase CLI is **not installed** here. The owner installs it (`npm install -g firebase-tools`) and runs `firebase login` to deploy.
- Functions region is `asia-south1`. It must match `functionsRegion` in `lib/core/config/backend_config.dart`.

## 8. How to run and test

```powershell
flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter run            # pick the Pixel_3a_API_34 emulator or a USB device
```

Deploying the rules (needs `firebase login`, the Firebase CLI, and the owner's approval): `firebase deploy --only firestore:rules --project usync-bf679`. Alternatively paste `firestore.rules` into the console (Firestore > Rules > Publish).

Deploying the room backend (needs the **Blaze plan**, the Firebase CLI and `firebase login`; the first deploy may ask to enable Cloud Functions, Cloud Build and Artifact Registry APIs):

```powershell
npm install -g firebase-tools
firebase login
cd functions
npm install --engine-strict=false
cd ..
firebase deploy --only functions,firestore:rules --project usync-bf679
```

## 9. Known limitations

- Calendar sync has not been run against Google or on a device.
- Repeating reminders stop after the queued ones (about two weeks for daily) until the app is opened again.
- The repeat rules sent to Google have been tested only against the in-memory calendar.
- Calendar sync only happens while the app is open: a change made in Google does not reach reminders or the widget until then.
- An imported event can be reminded twice, by Google Calendar and by USync.
- Multi-day Google events show on their first day only.
- Some Google entries, such as contact birthdays, may refuse changes; they are counted as "could not be synced".
- Edit, delete, restart persistence and offline behavior of Firestore events have not been checked on a device.
- **No security tests for the Firestore rules** (D17). Nothing automated proves that one user cannot read or write another user's data, or that the field validation works. The only related test is a unit test on the local (demo) repository, which checks per-user separation of the on-device store, not Firestore. Rules written without tests can also contain syntax or logic errors that only show up when they are deployed.
- The profile has no `preferences.timeZone` yet.
- A write the server rejects after the 5-second offline window is only logged. The UI has already treated it as saved.
- `FirestoreEventRepository` has no automated test beyond the codec.
- Demo mode keeps events on the device only, and rooms in memory (lost when the app closes).
- **Rooms do nothing against Firebase until the functions and the updated rules are deployed.** Before that the app shows "Rooms are not available yet" for room actions.
- The room Cloud Functions and the room rules have no automated tests (D17). Only a successful compile and the in-memory copy of the rules (D24) exist. Mistakes in the real backend would not be caught.
- Member names and photos are copied when someone joins and are not updated if they change their Google profile.
- Firebase App Check is not enabled, so the functions accept calls from any client that can sign in.
- No screen shows the audit log. There is no way to close a room that still has members (the host must remove everyone or transfer and leave).
- "Today" and "in N days" are computed when the list is built. They do not tick over at midnight while the app stays open.
- Malformed stored records are skipped (and counted in a log line) rather than repaired.
- No account deletion or export (`FR-AUTH-05`), no CI, no App Check.

## 10. Next steps

Owner:
0. **To make rooms work:** upgrade the Firebase project to the Blaze plan, install the Firebase CLI, log in, and run the deploy in §8. Then publish the updated rules (the deploy does this too).
1. Confirm the Firestore region (Project settings > General > Default GCP resource location).
2. ~~Deploy `firestore.rules`~~ Done on 2026-12-14. Any later change to `firestore.rules` must be published again (console paste or the deploy command above).
3. Confirm the defaults in §4, and decide on the `material_ui` migration.

Engineering:
1. On the phone, check edit, delete, restart persistence and airplane-mode behavior of events.
2. After the deploy, test rooms with two Google accounts on two devices: create, invite, join, seventh member refused, remove, transfer, leave.
3. Add CI (format, analyze, tests, build).
4. Next milestone is M4 (notifications). Its open decisions are listed in `REQUIREMENTS.md` §7 (acknowledgement rule, repeat cap, Very High dismissal).
