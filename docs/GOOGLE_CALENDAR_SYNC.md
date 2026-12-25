# Google Calendar Integration and Two-Way Sync

## 1. User-visible behavior
The app supports two-way synchronization between app events and Google Calendar calendars explicitly authorized by the user:
- App-created events can be written to a selected Google Calendar.
- Existing events from selected Google Calendars can be imported/displayed in the app.
- Changes made in Google Calendar should be reflected in the app.
- Changes made in the app should be reflected in Google Calendar.
- Sync status and authorization problems must be visible.

Google sign-in and Calendar API authorization are separate concepts. Signing in with Google does not automatically grant Calendar read/write access.

## 2. OAuth principles
- Use the official Google OAuth flow appropriate for Android.
- Request Calendar scopes only when the user enables calendar sync.
- Prefer the narrowest scope that supports the agreed feature set. Verify current Google scope classifications and verification requirements.
- Explain why read/write access is requested.
- Do not embed a client secret in the Android app.
- Securely store tokens. If server-side refresh is required, use a backend-managed encrypted secret store with strict access.
- Provide disconnect/revoke controls and handle revoked grants.
- Review Google API Services User Data Policy and Limited Use requirements before launch.

## 3. Calendar selection
Before sync starts, present available calendars and ask which should participate. Do not silently sync every calendar. Define whether the user chooses:
- one destination calendar for app-created events;
- one or more source calendars for imports;
- separate read and write calendars.

This exact UX is an open product decision.

## 4. Event identity and duplicate prevention
Maintain a mapping between local event ID and Google calendar/event IDs:
- `localEventId`
- `googleCalendarId`
- `googleEventId`
- `googleRecurringEventId` where relevant
- `etag` or equivalent version metadata
- `lastSyncedAt`
- `syncState`

Never identify an event solely by title and date. Use provider IDs and an idempotent mapping.

## 5. Synchronization model
Recommended model:
- Initial full sync for selected calendars.
- Store the provider's incremental sync token.
- Poll or request sync when app resumes and on a suitable background schedule.
- Use push notifications/watch channels only if their lifecycle and renewal requirements are implemented correctly.
- When a sync token expires or becomes invalid, run a full reconciliation.
- Use retries with exponential backoff for transient errors.
- Respect API quotas and avoid tight polling.

Calendar API sync tokens are per calendar and have provider-defined behavior. Confirm current API documentation during implementation.

## 6. Conflict resolution
A conflict occurs when an event changes in both systems before either update is observed. Recommended initial policy:
- Compare provider version/etag and local `updatedAt`.
- Preserve both versions or ask user when a true concurrent edit is detected.
- Do not silently overwrite important changes.
- Store tombstones for deletions to prevent deleted events from reappearing.
- Make update operations idempotent.

Final conflict policy must be confirmed before production.

## 7. Recurrence
- Store a canonical recurrence representation in the app domain.
- Map to/from Google Calendar recurrence rules (RFC 5545-style RRULE where supported).
- Test daylight-saving transitions and time-zone changes.
- Distinguish an all-day date from a timed event.
- Handle recurring-series edits versus single-instance exceptions.
- Do not expand infinite recurrence series into an unbounded number of local documents. Fetch a bounded date window or store series plus exceptions.

## 8. Shared room event sync
Important unresolved product choice: if a room event is shared among six people, whose Google Calendar receives it?
Possible policies:
1. Only the creator's selected calendar.
2. Every member who has opted in, each receiving their own Google Calendar copy.
3. Members choose per event.
Do not implement a policy until selected. If per-member copies are used, maintain separate provider mappings per member and define what happens when a member leaves the room.

## 9. Failure states
Handle:
- user denies Calendar permission;
- access token expires;
- refresh token is revoked/invalid;
- calendar deleted or access removed;
- quota exceeded;
- network unavailable;
- sync token expired;
- event deleted externally;
- duplicate or conflicting updates;
- account switched;
- user disconnects Calendar.

Show a sync state such as `Synced`, `Syncing`, `Needs attention`, or `Not connected`, with a retry or reconnect action.

## 10. Acceptance tests
- Create app event and verify one Google event is created.
- Re-run sync and verify no duplicate is created.
- Update app event and verify mapped Google event updates.
- Update Google event and verify app mirror updates.
- Delete in either system and verify agreed deletion policy.
- Revoke Calendar access and verify app handles it without crashing or losing local data.
- Test recurring events, exceptions, all-day events, time zones, and DST boundaries.

## 11. As built (2026-12-26)
The open points above are settled in `DECISIONS.md`, "Google Calendar sync". In short: one chosen calendar, both directions, 1 month back to 12 ahead, newest change wins, deletions copied, sync on app open and on demand, all on the phone. Code is in `lib/features/calendar_sync/`. Shared room events (section 8) are not built.

## 12. Google Cloud setup (project `usync-bf679`)
1. APIs & Services > Library > **Google Calendar API** > Enable.
2. Google Auth Platform > Data access > Add or remove scopes: `.../auth/calendar.events` and `.../auth/calendar.calendarlist.readonly`.
3. Google Auth Platform > Audience: while the status is *Testing*, add each Google account as a test user. Google ends a test user's access after 7 days, so expect to reconnect weekly.
4. Before a public release, submit the app for Google's verification of these scopes.
