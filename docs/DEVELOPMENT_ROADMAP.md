# Development Roadmap and Delivery Checklist

## 1. Delivery approach
Build in vertical slices. Do not ask an AI coding agent to generate the whole production app in one pass. Each milestone must compile, have tests, and be reviewable.

## 2. Milestones
Status as of 2026-12-14: M1 is done, M2 is code complete, and M3 (rooms) is code complete in the app and the Cloud Functions but not deployed or tried on a device (needs the Blaze plan and a deploy; see `DECISIONS.md` §8). Google sign-in and saving an event to Firestore are confirmed on a physical phone, and the Security Rules are published. Still open: checking edit, delete and offline behavior on the device, and CI. There are no automated tests for the Firestore rules (owner decision, `DECISIONS.md` D17). M0 spikes (notifications, Calendar OAuth) are not done. See `DECISIONS.md` §1 and §10.

### Milestone 0 — Product decisions and technical spike
- Resolve the open decisions in `REQUIREMENTS.md`.
- Verify current Google OAuth scopes and Calendar API sync model.
- Spike Flutter Google sign-in and Calendar consent.
- Spike Android notification/full-screen/exact-alarm behavior on physical devices.
- Compare Firebase and Supabase with a small room/message prototype.
- Decide package versions and document package rationale.

Exit criteria: architecture approved; Android limitations documented; data-sharing and notification semantics decided.

### Milestone 1 — Foundation and authentication
- Create Flutter project and environments.
- Configure Firebase projects.
- Implement Google sign-in and profile.
- Add navigation, theme, logging, error handling, dependency injection.
- Set up CI for format, analyze, tests, and Android build.

Exit criteria: sign-in/out works; no secrets in repository; CI green.

### Milestone 2 — Personal events
- Implement occasions and normal events.
- Add recurrence model and date/time-zone handling.
- Add local persistence/cache as needed.
- Add event CRUD and validation.

Exit criteria: personal event lifecycle works offline/online; recurrence tests pass.

### Milestone 3 — Rooms and membership
- Create room, invite token, join, leave, remove member.
- Enforce six-member maximum transactionally.
- Support multiple rooms.
- Add room security rules and emulator tests.

Exit criteria: capacity/race/security tests pass; leaving room preserves personal data.

### Milestone 4 — Notifications
- Normal local reminders.
- High repeating reminders with explicit acknowledgement and expiry.
- Very High Android spike integrated with permission diagnostics and fallback.
- Backend task queue for shared reminders.

Exit criteria: test matrix completed on physical devices; unsupported behaviors are explained honestly.

### Milestone 5 — Google Calendar sync
- Calendar connection and calendar selection.
- Initial import and export.
- Incremental sync and conflict/deletion handling.
- Recurrence mapping.
- Disconnect/revoke handling.

Exit criteria: create/update/delete and repeat sync are idempotent; no duplicate events in test suite.

### Milestone 6 — Room messages
- Text-only messages.
- Per-recipient read receipts.
- Normal and High message notifications.
- Stop reminders when read or membership ends.
- Rate limits and privacy controls.

Exit criteria: read receipt and reminder cancellation tests pass.

### Milestone 7 — Hardening and release
- Accessibility and UX review.
- Security review and rules tests.
- Crash/error monitoring privacy review.
- Load/cost testing.
- Play policy and permission declaration review.
- Store listing, privacy policy, data safety disclosures.
- Production backups and incident response plan.

Exit criteria: release checklist signed off; critical/high bugs closed.

### Needed for the first Play release (added 2026-12-26)
- About screen: version, privacy policy, terms, contact, open-source licences, delete account.
- Privacy policy page on the web; account deletion in the app and by web link (FR-AUTH-05).
- Release signing key (release builds are debug-signed today) and the Play signing SHA-1 added to Firebase, or Google sign-in fails in the Play build.
- Google verification of the calendar scopes.
- Closed test with 12 testers for 14 days, if the developer account is personal.

### Milestone 8 — Income (after the Play release; owner, 2026-12-26; not approved in detail)
1. Subscription with Google Play Billing; purchases verified in a Cloud Function; only the server writes entitlements; restore and cancel links.
2. Themes (build them first), sold singly and included in the subscription.
3. Ads with **AdMob** (AdSense is for websites): never in chat, the alarm screen, lock screen or widget; consent form where required; removed by the subscription. Google Calendar data must never be used for ads.

## 3. Definition of done checklist
- [ ] Requirement linked to implementation and tests.
- [ ] Loading, empty, offline, and error states implemented.
- [ ] Authorization enforced on backend and tested.
- [ ] Sensitive data excluded from logs and analytics.
- [ ] Accessibility checked.
- [ ] `dart format` completed.
- [ ] `flutter analyze` passes.
- [ ] Unit/widget/integration tests pass.
- [ ] Android build succeeds.
- [ ] Docs updated.
- [ ] Known limitations recorded.

## 4. Suggested CI checks
```bash
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
flutter build apk --debug
```
Add Firebase Emulator Suite tests for Firestore Rules and Functions. Add integration tests for authentication, room membership, Calendar sync, and notification flows where feasible.

## 5. AI agent task template
Use this template with Claude Code:

> Read `CLAUDE.md` and the relevant specification documents before changing code.
> Task: [one specific feature].
> Constraints: follow the architecture and security rules; do not invent unresolved product behavior.
> First inspect the repository and propose a short implementation plan. Identify open decisions.
> Then implement the smallest complete vertical slice with tests.
> Run formatting, static analysis, and relevant tests.
> Report changed files, commands and results, remaining risks, and any decisions requiring approval.
> Do not modify unrelated features.

## 6. Open implementation decisions
Track decisions here with status, owner, and date. Resolved decisions and defaults are logged in `DECISIONS.md`. Initial unresolved items:
- [x] Event required fields and recurrence: minimal fields, yearly only (2026-12-06, product owner). Defaults for leap days, category edits and past events are in `DECISIONS.md` §3 and await confirmation.
- [ ] Security tests for Firestore rules: the owner declined automated emulator tests on 2026-12-11 (`DECISIONS.md` D17). This conflicts with the M3 exit criteria ("security tests pass"), the release checklist and `CLAUDE.md`. Revisit before building rooms.
- [ ] Shared room events: build **last** (owner, 2026-12-25). Not in any milestone yet.
- [ ] Room event visibility: all members or selected members?
- [ ] Event shared to multiple rooms: reference, duplicate, or one canonical event with multiple scopes?
- [x] High reminder acknowledgement semantics: Done button (2026-12-23).
- [ ] Very High alert dismissal/completion semantics and max alert duration.
- [x] Repeat reminder expiry/count cap: 10 minutes for event reminders (2026-12-23); messages still open.
- [ ] Message maximum length and rate limits.
- [ ] Message edit/delete policy.
- [x] Host departure and ownership transfer: the host must transfer before leaving; a sole host leaving closes the room (2026-12-14, product owner; `DECISIONS.md` D20).
- [x] Invite token expiry and usage policy: multi-use, 7 days, revocable by the host (2026-12-14, product owner; D19).
- [x] Room member visibility: name and photo only, no email (2026-12-14, product owner; D21).
- [x] Calendar selection defaults and read-only/import policy: the user picks one writable calendar (2026-12-26).
- [ ] Shared event calendar fan-out policy.
- [x] Calendar conflict resolution policy: newest change wins, deletion beats edit (2026-12-26).
- [ ] Account deletion and retention policy.
- [ ] Launch geography and applicable privacy/legal requirements.

Monetisation (Milestone 8):
- [ ] What is free and what is paid. Proposed: all current features free; subscription removes ads and unlocks themes; reminders are never paid.
- [ ] A subscription covers one person or a whole room.
- [ ] Prices and launch countries.
- [x] Themes: six, whole app, chosen per person (see `DECISIONS.md`, "Themes"). Which are paid is open.

## 7. Release readiness checklist
- [ ] Google OAuth consent screen and scope verification requirements checked.
- [ ] Google Calendar API quotas and policy reviewed.
- [ ] Android notification permission flow tested.
- [ ] Exact alarm/full-screen intent eligibility and Play policy reviewed.
- [ ] Privacy policy accurately describes Calendar and message data use.
- [ ] Firestore rules deny cross-user and non-member access.
- [ ] Invitation token brute-force/rate-limit protections tested.
- [ ] FCM payloads avoid unnecessary personal content.
- [ ] Backup/restore and account deletion processes tested.
- [ ] Real-device OEM notification matrix completed.
