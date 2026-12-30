# Android Notification and Alarm-Like Reminder System

## 1. Product intent
Provide reminders that are noticeable and actionable without claiming capabilities Android does not grant. The app must respect notification permissions, user settings, silent mode, Do Not Disturb, battery restrictions, OEM behavior, and Google Play policy.

## 2. Priority behavior
| Priority | Intended behavior |
|---|---|
| Normal | One notification at the scheduled time |
| High | Repeat notification every 2 minutes until acknowledged or reminder expires |
| Very High | No snooze; attempt alarm-like full-screen lock-screen alert; user dismisses |

For messages:
| Priority | Intended behavior |
|---|---|
| Normal | Notify recipient once; sender sees per-recipient read receipt |
| High | Repeat every 2 minutes until that recipient reads the message or reminder expires |

## 3. Important platform constraints
- Android 13+ runtime notification permission affects ordinary notification delivery.
- Exact alarms are subject to Android version-specific permission and policy restrictions. Do not assume the app can schedule exact alarms without user approval or eligibility.
- Full-screen intents are restricted and subject to platform and Google Play policy. The app must meet the permitted use case and request special access only when appropriate.
- Lock-screen visibility is controlled by device/user settings and notification privacy.
- Silent mode and Do Not Disturb are user-controlled. An app cannot guarantee sound through them. A visual heads-up/full-screen experience may also be limited by system state, permission, or OEM implementation.
- Background execution and battery optimization differ across manufacturers. Avoid relying on a permanently running background service.
- Verify current Android API behavior and Play policy before implementation.

## 4. Recommended implementation layers
### Flutter layer
- Priority selection and permission education.
- Notification settings screen.
- Local notification scheduling for local events.
- Deep links from notifications to event/message.
- In-app acknowledgement and dismissal.

### Android native layer
Use a maintained plugin where it meets requirements. If not, implement a narrow Kotlin platform plugin for:
- checking exact-alarm capability;
- checking/requesting full-screen intent special access where applicable;
- creating notification channels with correct importance/category;
- scheduling/cancelling exact alarms when permitted;
- launching the appropriate activity for a full-screen notification;
- handling boot/time/time-zone changes and rescheduling if required.

Keep platform-specific code isolated and documented.

### Backend layer
- Schedule remote reminders for room events/messages.
- Use a task queue or scheduled worker rather than an unbounded polling loop.
- Stop reminders when recipient reads, acknowledges, leaves room, is removed, or the source is cancelled/expired.
- FCM is a delivery transport, not a guaranteed alarm clock.

## 5. Very High alert flow

```mermaid
sequenceDiagram
  participant User
  participant App as Flutter App
  participant OS as Android OS
  participant Alarm as Alarm/Notification
  User->>App: Enables Very High reminders
  App->>User: Explains exact alarm/full-screen limitations
  User->>OS: Grants applicable permissions/settings
  App->>OS: Schedules alarm/notification
  OS->>Alarm: Trigger at due time
  Alarm->>OS: Request full-screen notification presentation
  OS-->>User: Show alert if allowed by OS/device settings
  User->>App: Dismisses alert
  App->>OS: Cancels alert and updates event state
```

If full-screen presentation is unavailable, show the highest-priority permitted notification and explain the limitation in settings. Do not disguise the app as a phone call or misuse call/alarm categories to bypass policy.

## 6. Repeating High reminders
- Define an acknowledgement action before implementation. Recommended candidate: explicit `Done` or `Acknowledge`, not merely opening the notification.
- Use a stable reminder ID and idempotent schedule.
- Enforce an expiry/cap to avoid infinite reminders.
- Do not schedule duplicate alarms after app restart or resync.
- Cancel all pending reminders when acknowledged, event deleted, or membership becomes ineligible.
- For shared room events, define whether every member receives the same reminder and whether acknowledgement by one member stops it for everyone. Recommended default for investigation: per-recipient acknowledgement.

## 7. Message read semantics
Recommended read rule: mark a message read when the recipient opens the room and the message is actually visible in the foreground. Do not mark read merely because FCM delivered it or the OS displayed a notification. Update receipt once and cancel that recipient's high-priority reminder.

## 8. Permission onboarding sequence
Do not ask for every permission at first launch.
1. Explain notifications when user creates their first reminder.
2. Request Android notification permission when needed.
3. When user enables Very High reminders, explain full-screen and exact-alarm requirements separately.
4. Deep-link to system settings only when needed and supported.
5. Re-check permissions on app resume.
6. Offer a diagnostics screen showing which capabilities are enabled and the fallback behavior.

## 9. Device test matrix
Test real devices where possible:
- Android 12, 13, 14, 15, and current supported release.
- Pixel/AOSP-like device plus at least two major OEM variants.
- App foreground/background/force-stopped.
- Screen on/off and device locked.
- Normal, silent, vibrate, and DND.
- Battery saver and restricted background mode.
- Notification permission denied.
- Exact alarm access denied.
- Full-screen access unavailable.
- Reboot and time-zone change.
Record observed behavior; do not infer reliability from emulator alone.

### Checking a phone that stays silent
1. Settings > Reminders > Send a test reminder: one arrives at once, one after a minute. It names any notification category that is switched off.
2. Neither: check the app's notification switch and each notification category in the phone's settings, and Do Not Disturb.
3. Only the first: turn on Autostart and remove battery limits (Xiaomi, Redmi and similar).
4. Reminders are planned on each phone, so open USync there once after adding items elsewhere. Chat never notifies the sender's own account.

## 10. Safety and user experience
- Provide a clear way to disable Very High behavior globally.
- Avoid an endless audible loop.
- Provide sensible expiry and escalation caps.
- Do not use manipulative copy or hide system settings.
- Make message notification previews configurable to protect privacy on lock screens.

## 11. Decided behavior (2026-12-23)
See `DECISIONS.md`, "Reminder decisions" and "Quick add, repeats and to-dos". Repeating items have several occurrences queued ahead; a to-do with no date never notifies. High: Done button, 10-minute cap. Very High: hold to dismiss, 2 minutes of ringing. Time: event start, or 9 AM for all-day items.
