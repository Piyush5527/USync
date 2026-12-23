import 'dart:async';
import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../domain/reminder.dart';
import '../domain/reminder_scheduler.dart';
import 'prefs_acknowledgement_store.dart';

const _doneAction = 'done';

/// Runs in a background isolate when Done is pressed on a notification.
@pragma('vm:entry-point')
Future<void> onReminderActionInBackground(NotificationResponse response) async {
  final key = response.payload;
  if (response.actionId != _doneAction || key == null) return;
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  await PrefsAcknowledgementStore().add(key);
  await _cancelKey(FlutterLocalNotificationsPlugin(), key);
}

Future<void> _cancelKey(
  FlutterLocalNotificationsPlugin plugin,
  String key,
) async {
  for (var i = 0; i < attemptsWhenRepeating; i++) {
    await plugin.cancel(id: reminderId(key, i));
  }
}

String _eventIdOf(String key) => key.substring(0, key.lastIndexOf('@'));

class LocalNotificationScheduler implements ReminderScheduler {
  LocalNotificationScheduler._(this._plugin);

  static Future<LocalNotificationScheduler> create() async {
    final scheduler =
        LocalNotificationScheduler._(FlutterLocalNotificationsPlugin());
    await scheduler._plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      onDidReceiveNotificationResponse: (response) {
        final key = response.payload;
        if (key != null) scheduler._opened.add(_eventIdOf(key));
      },
      onDidReceiveBackgroundNotificationResponse: onReminderActionInBackground,
    );
    return scheduler;
  }

  final FlutterLocalNotificationsPlugin _plugin;
  final _opened = StreamController<String>.broadcast();

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  @override
  Stream<String> get openedEvents => _opened.stream;

  @override
  Future<String?> launchEventId() async {
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details?.didNotificationLaunchApp != true) return null;
    final key = details?.notificationResponse?.payload;
    return key == null ? null : _eventIdOf(key);
  }

  @override
  Future<ReminderPermissions> permissions() async => ReminderPermissions(
        notifications: await _android?.areNotificationsEnabled() ?? false,
        exactAlarms: await _android?.canScheduleExactNotifications() ?? false,
      );

  @override
  Future<void> requestNotifications() async =>
      _android?.requestNotificationsPermission();

  @override
  Future<void> requestExactAlarms() async =>
      _android?.requestExactAlarmsPermission();

  @override
  Future<void> replaceAll(List<Reminder> reminders) async {
    final wanted = {for (final r in reminders) r.id};
    for (final pending in await _plugin.pendingNotificationRequests()) {
      if (!wanted.contains(pending.id)) await _plugin.cancel(id: pending.id);
    }
    final exact = (await permissions()).exactAlarms;
    for (final reminder in reminders) {
      // The time may have passed while earlier ones were being scheduled.
      if (!reminder.fireAt.isAfter(DateTime.now())) continue;
      await _schedule(reminder, exact);
    }
  }

  Future<void> _schedule(Reminder reminder, bool exact) {
    final repeats = reminder.repeats;
    final lastAttempt = reminder.attempt == attemptsWhenRepeating - 1;
    return _plugin.zonedSchedule(
      id: reminder.id,
      title: reminder.title,
      body: repeats ? 'Press Done to stop reminding.' : 'Reminder',
      payload: reminder.key,
      scheduledDate: tz.TZDateTime.from(reminder.fireAt, tz.UTC),
      // Idle devices throttle other exact alarms to about one per 9 minutes.
      androidScheduleMode: !exact
          ? AndroidScheduleMode.inexactAllowWhileIdle
          : repeats
              ? AndroidScheduleMode.alarmClock
              : AndroidScheduleMode.exactAllowWhileIdle,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          repeats ? 'reminders_high' : 'reminders_normal',
          repeats ? 'High priority reminders' : 'Reminders',
          importance: repeats ? Importance.max : Importance.high,
          priority: repeats ? Priority.max : Priority.high,
          category: AndroidNotificationCategory.reminder,
          visibility: NotificationVisibility.private,
          // Cleared when the next repeat arrives, so they do not pile up.
          timeoutAfter:
              repeats && !lastAttempt ? repeatEvery.inMilliseconds : null,
          actions: repeats
              ? const [AndroidNotificationAction(_doneAction, 'Done')]
              : null,
        ),
      ),
    );
  }

  @override
  Future<void> cancel(String key) => _cancelKey(_plugin, key);

  @override
  Future<void> cancelAll() => _plugin.cancelAll();
}
