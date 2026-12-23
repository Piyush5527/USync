import 'package:flutter/foundation.dart';

import 'reminder.dart';

@immutable
class ReminderPermissions {
  const ReminderPermissions({
    required this.notifications,
    required this.exactAlarms,
  });

  static const granted =
      ReminderPermissions(notifications: true, exactAlarms: true);

  final bool notifications;

  /// Without it reminders can arrive late.
  final bool exactAlarms;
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

  /// Event ids of tapped reminders.
  Stream<String> get openedEvents;

  /// Event id if a reminder launched the app.
  Future<String?> launchEventId();
}

/// Occurrences the user marked Done.
abstract interface class AcknowledgementStore {
  Future<Set<String>> load();

  Future<void> add(String key);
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
  Stream<String> get openedEvents => const Stream.empty();

  @override
  Future<String?> launchEventId() async => null;
}

class InMemoryAcknowledgementStore implements AcknowledgementStore {
  final _keys = <String>{};

  @override
  Future<Set<String>> load() async => {..._keys};

  @override
  Future<void> add(String key) async => _keys.add(key);
}
