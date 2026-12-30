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

/// Test reminders from Settings open nothing and survive rescheduling.
const _testPrefix = 'test:';
const _testNowId = 1;
const _testLaterId = 2;

const _normalDetails = AndroidNotificationDetails(
  'reminders_normal',
  'Reminders',
  importance: Importance.high,
  priority: Priority.high,
  category: AndroidNotificationCategory.reminder,
  visibility: NotificationVisibility.private,
);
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
        if (payload != null && !payload.startsWith(_testPrefix)) {
          scheduler._taps.add(_tapFrom(payload));
        }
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
    return payload == null || payload.startsWith(_testPrefix)
        ? null
        : _tapFrom(payload);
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
  Future<void> requestNotifications() async {
    final allowed = await _android?.requestNotificationsPermission() ?? false;
    // Older Android has no dialog; its switch is in system settings.
    if (!allowed) {
      await _alarmChannel
          .invokeMethod<void>('openNotificationSettingsIfBlocked');
    }
  }

  @override
  Future<void> openAppSettings() =>
      _alarmChannel.invokeMethod<void>('openAppSettings');

  @override
  Future<List<String>> sendTest() async {
    final exact = (await permissions()).exactAlarms;
    const details = NotificationDetails(android: _normalDetails);
    await _plugin.show(
      id: _testNowId,
      title: 'Test reminder 1 of 2',
      body: 'Shown straight away.',
      payload: '${_testPrefix}now',
      notificationDetails: details,
    );
    await _plugin.zonedSchedule(
      id: _testLaterId,
      title: 'Test reminder 2 of 2',
      body: 'Scheduled a minute ago.',
      payload: '${_testPrefix}later',
      scheduledDate: tz.TZDateTime.now(tz.UTC).add(const Duration(minutes: 1)),
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      notificationDetails: details,
    );
    // Android accepts these even when their category is switched off.
    final channels = await _android?.getNotificationChannels() ?? const [];
    return [
      for (final channel in channels)
        if (channel.importance == Importance.none) channel.name,
    ];
  }

  @override
  Future<void> requestExactAlarms() async =>
      _android?.requestExactAlarmsPermission();

  @override
  Future<void> replaceAll(List<Reminder> reminders) async {
    final wanted = {for (final r in reminders) r.id};
    for (final pending in await _plugin.pendingNotificationRequests()) {
      final payload = pending.payload ?? '';
      final other =
          payload.startsWith(_messagePrefix) || payload.startsWith(_testPrefix);
      if (!other && !wanted.contains(pending.id)) {
        await _plugin.cancel(id: pending.id);
      }
    }
    final exact = (await permissions()).exactAlarms;
    var failed = 0;
    for (final reminder in reminders) {
      // The time may have passed while earlier ones were being scheduled.
      if (!reminder.fireAt.isAfter(DateTime.now())) continue;
      // One that cannot be scheduled must not cost the rest.
      try {
        await _schedule(reminder, exact);
      } on Object {
        failed++;
      }
    }
    if (failed > 0) throw StateError('$failed reminders not scheduled');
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
        return _normalDetails;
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
