import 'dart:async';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/services.dart';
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

const _alarmPrefix = 'alarm:';

/// Message notifications are not part of the event schedule.
const _messagePrefix = 'msg:';
const _alarmChannel = MethodChannel('usync/alarm');

/// Android's FLAG_INSISTENT: repeat the sound until cancelled.
const _insistent = 4;

ReminderTap _tapFrom(String payload) {
  if (payload.startsWith(_messagePrefix)) {
    return ReminderTap(payload, roomId: payload.split(':')[1]);
  }
  return payload.startsWith(_alarmPrefix)
      ? ReminderTap(payload.substring(_alarmPrefix.length), isAlarm: true)
      : ReminderTap(payload);
}

class LocalNotificationScheduler implements ReminderScheduler {
  LocalNotificationScheduler._(this._plugin);

  static Future<LocalNotificationScheduler> create() async {
    final scheduler =
        LocalNotificationScheduler._(FlutterLocalNotificationsPlugin());
    await scheduler._plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_usync'),
      ),
      onDidReceiveNotificationResponse: (response) {
        final payload = response.payload;
        if (payload != null) scheduler._taps.add(_tapFrom(payload));
      },
      onDidReceiveBackgroundNotificationResponse: onReminderActionInBackground,
    );
    return scheduler;
  }

  final FlutterLocalNotificationsPlugin _plugin;
  final _taps = StreamController<ReminderTap>.broadcast();

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  @override
  Stream<ReminderTap> get taps => _taps.stream;

  @override
  Future<ReminderTap?> launchTap() async {
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details?.didNotificationLaunchApp != true) return null;
    final payload = details?.notificationResponse?.payload;
    return payload == null ? null : _tapFrom(payload);
  }

  @override
  Future<void> endAlarm() => _alarmChannel.invokeMethod('endAlarm');

  @override
  Future<void> requestFullScreen() async =>
      _android?.requestFullScreenIntentPermission();

  @override
  Future<ReminderPermissions> permissions() async => ReminderPermissions(
        notifications: await _android?.areNotificationsEnabled() ?? false,
        exactAlarms: await _android?.canScheduleExactNotifications() ?? false,
        fullScreen:
            await _alarmChannel.invokeMethod<bool>('canUseFullScreen') ?? false,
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
      final message = pending.payload?.startsWith(_messagePrefix) ?? false;
      if (!message && !wanted.contains(pending.id)) {
        await _plugin.cancel(id: pending.id);
      }
    }
    final exact = (await permissions()).exactAlarms;
    for (final reminder in reminders) {
      // The time may have passed while earlier ones were being scheduled.
      if (!reminder.fireAt.isAfter(DateTime.now())) continue;
      await _schedule(reminder, exact);
    }
  }

  Future<void> _schedule(Reminder reminder, bool exact) {
    final alarm = reminder.kind == ReminderKind.alarm;
    return _plugin.zonedSchedule(
      id: reminder.id,
      title: reminder.title,
      body: switch (reminder.kind) {
        ReminderKind.single => 'Reminder',
        ReminderKind.repeat => 'Press Done to stop reminding.',
        ReminderKind.alarm => 'Open to dismiss.',
        ReminderKind.missed => 'Missed reminder',
      },
      payload: alarm ? '$_alarmPrefix${reminder.key}' : reminder.key,
      scheduledDate: tz.TZDateTime.from(reminder.fireAt, tz.UTC),
      // Idle devices throttle other exact alarms to about one per 9 minutes.
      androidScheduleMode: !exact
          ? AndroidScheduleMode.inexactAllowWhileIdle
          : reminder.kind == ReminderKind.single
              ? AndroidScheduleMode.exactAllowWhileIdle
              : AndroidScheduleMode.alarmClock,
      notificationDetails:
          NotificationDetails(android: _androidDetails(reminder)),
    );
  }

  AndroidNotificationDetails _androidDetails(Reminder reminder) {
    switch (reminder.kind) {
      case ReminderKind.single:
      case ReminderKind.missed:
        return const AndroidNotificationDetails(
          'reminders_normal',
          'Reminders',
          importance: Importance.high,
          priority: Priority.high,
          category: AndroidNotificationCategory.reminder,
          visibility: NotificationVisibility.private,
        );
      case ReminderKind.repeat:
        final last = reminder.attempt == attemptsWhenRepeating - 1;
        return AndroidNotificationDetails(
          'reminders_high',
          'High priority reminders',
          importance: Importance.max,
          priority: Priority.max,
          category: AndroidNotificationCategory.reminder,
          visibility: NotificationVisibility.private,
          // Cleared when the next repeat arrives, so they do not pile up.
          timeoutAfter: last ? null : repeatEvery.inMilliseconds,
          actions: const [AndroidNotificationAction(_doneAction, 'Done')],
        );
      case ReminderKind.alarm:
        return AndroidNotificationDetails(
          'reminders_alarm',
          'Very high priority alarms',
          importance: Importance.max,
          priority: Priority.max,
          category: AndroidNotificationCategory.alarm,
          visibility: NotificationVisibility.private,
          fullScreenIntent: true,
          ongoing: true,
          autoCancel: false,
          sound: const UriAndroidNotificationSound(
              'content://settings/system/alarm_alert'),
          audioAttributesUsage: AudioAttributesUsage.alarm,
          additionalFlags: Int32List.fromList([_insistent]),
          timeoutAfter: alarmRingsFor.inMilliseconds,
        );
    }
  }

  @override
  Future<void> cancel(String key) => _cancelKey(_plugin, key);

  @override
  Future<void> cancelAll() => _plugin.cancelAll();
}
