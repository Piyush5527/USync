import 'package:flutter/foundation.dart';

import 'reminder.dart';

@immutable
class ReminderPermissions {
  const ReminderPermissions({
    required this.notifications,
    required this.exactAlarms,
    this.fullScreen = true,
  });

  static const granted =
      ReminderPermissions(notifications: true, exactAlarms: true);

  final bool notifications;

  /// Without it reminders can arrive late.
  final bool exactAlarms;

  /// Without it a Very High alarm is only a notification.
  final bool fullScreen;
}

/// A tapped reminder, or an alarm that opened the app.
@immutable
class ReminderTap {
  const ReminderTap(this.key, {this.isAlarm = false, this.roomId});

  final String key;
  final bool isAlarm;

  /// Set for a message notification.
  final String? roomId;
}

/// The device's notification system.
abstract interface class ReminderScheduler {
  /// Schedules [reminders] and cancels any other pending one.
  Future<void> replaceAll(List<Reminder> reminders);

  /// Stops all repeats of one occurrence, including a shown notification.
  Future<void> cancel(String key);

  Future<void> cancelAll();

  Future<ReminderPermissions> permissions();

  Future<void> requestNotifications();

  Future<void> requestExactAlarms();

  Future<void> requestFullScreen();

  Stream<ReminderTap> get taps;

  /// Set if a reminder launched the app.
  Future<ReminderTap?> launchTap();

  /// Stops showing the app over the lock screen.
  Future<void> endAlarm();

  /// Shows one now and one in a minute. Returns the notification categories
  /// turned off in phone settings.
  Future<List<String>> sendTest();

  Future<void> openAppSettings();
}

/// The user's global switch for Very High alarms.
abstract interface class AlarmPreference {
  bool get fullScreenAlarms;

  Future<void> setFullScreenAlarms(bool on);
}

class InMemoryAlarmPreference implements AlarmPreference {
  @override
  bool fullScreenAlarms = true;

  @override
  Future<void> setFullScreenAlarms(bool on) async => fullScreenAlarms = on;
}

/// Occurrences the user marked Done.
abstract interface class AcknowledgementStore {
  Future<Set<String>> load();

  Future<void> add(String key);

  Future<void> remove(String key);
}

/// Used in tests and wherever there is no notification system.
class NoopReminderScheduler implements ReminderScheduler {
  const NoopReminderScheduler();

  @override
  Future<void> replaceAll(List<Reminder> reminders) async {}

  @override
  Future<void> cancel(String key) async {}

  @override
  Future<void> cancelAll() async {}

  @override
  Future<ReminderPermissions> permissions() async =>
      ReminderPermissions.granted;

  @override
  Future<void> requestNotifications() async {}

  @override
  Future<void> requestExactAlarms() async {}

  @override
  Future<void> requestFullScreen() async {}

  @override
  Stream<ReminderTap> get taps => const Stream.empty();

  @override
  Future<ReminderTap?> launchTap() async => null;

  @override
  Future<void> endAlarm() async {}

  @override
  Future<List<String>> sendTest() async => const [];

  @override
  Future<void> openAppSettings() async {}
}

class InMemoryAcknowledgementStore implements AcknowledgementStore {
  final _keys = <String>{};

  @override
  Future<Set<String>> load() async => {..._keys};

  @override
  Future<void> add(String key) async => _keys.add(key);

  @override
  Future<void> remove(String key) async => _keys.remove(key);
}
