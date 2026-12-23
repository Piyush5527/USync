import '../../../core/time/calendar_date.dart';
import '../../../core/time/time_zone_service.dart';
import '../../events/domain/event.dart';
import '../../events/domain/next_occurrence.dart';
import 'reminder.dart';

const allDayReminderHour = 9;

/// Android limits pending alarms, so only the soonest are scheduled.
const maxScheduledReminders = 100;

/// Every reminder still to fire, soonest first.
List<Reminder> planReminders(
  List<Event> events,
  DateTime now,
  TimeZoneService zones, {
  Set<String> acknowledged = const {},
}) {
  final nowUtc = now.toUtc();
  final reminders = <Reminder>[];
  for (final event in events) {
    if (event.isDeleted) continue;
    final start = reminderStart(event, nowUtc, zones);
    if (start == null) continue;
    final key = reminderKey(event.id, start);
    if (acknowledged.contains(key)) continue;

    final attempts = repeatsFor(event.priority) ? attemptsWhenRepeating : 1;
    for (var i = 0; i < attempts; i++) {
      final fireAt = start.add(repeatEvery * i);
      if (!fireAt.isAfter(nowUtc)) continue;
      reminders.add(Reminder(
        key: key,
        eventId: event.id,
        attempt: i,
        fireAt: fireAt,
        title: event.title,
        priority: event.priority,
      ));
    }
  }
  reminders.sort((a, b) => a.fireAt.compareTo(b.fireAt));
  return reminders.take(maxScheduledReminders).toList();
}

/// First reminder time of the current or next occurrence. An occurrence stays
/// current for [repeatWindow] so its repeats are not dropped once it starts.
DateTime? reminderStart(Event event, DateTime now, TimeZoneService zones) {
  final occurrence = nextOccurrence(event, now.subtract(repeatWindow), zones);
  if (occurrence == null) return null;
  return occurrence.startUtc ??
      zones.toUtc(
        WallTime(occurrence.date, allDayReminderHour, 0),
        zones.deviceZoneId,
      );
}

String reminderKey(String eventId, DateTime start) =>
    '$eventId@${start.millisecondsSinceEpoch}';

/// Key of the reminder that is repeating right now, or null.
String? ringingReminderKey(Event event, DateTime now, TimeZoneService zones) {
  if (!repeatsFor(event.priority)) return null;
  final start = reminderStart(event, now, zones);
  if (start == null) return null;
  final since = now.toUtc().difference(start);
  if (since.isNegative || since >= repeatWindow) return null;
  return reminderKey(event.id, start);
}
