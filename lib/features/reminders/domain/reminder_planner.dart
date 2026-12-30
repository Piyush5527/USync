import '../../../core/time/calendar_date.dart';
import '../../../core/time/time_zone_service.dart';
import '../../events/domain/event.dart';
import '../../events/domain/next_occurrence.dart';
import 'reminder.dart';

const allDayReminderHour = 9;

/// Android limits pending alarms, so only the soonest are scheduled.
const maxScheduledReminders = 200;

/// How many repeats are queued ahead. They are topped up whenever the app is
/// opened.
int repeatsAhead(RecurrenceFrequency? every) => switch (every) {
      RecurrenceFrequency.daily => 14,
      RecurrenceFrequency.weekly => 8,
      RecurrenceFrequency.monthly => 6,
      RecurrenceFrequency.yearly || null => 1,
    };

/// Every reminder still to fire, soonest first.
List<Reminder> planReminders(
  List<Event> events,
  DateTime now,
  TimeZoneService zones, {
  Set<String> acknowledged = const {},
  bool fullScreenAlarms = true,
}) {
  final nowUtc = now.toUtc();
  final reminders = <Reminder>[];
  for (final event in events) {
    if (event.isDeleted || event.isDone) continue;
    // A record that cannot be read must not cost everyone else's reminders.
    try {
      final steps = _stepsFor(event.priority, fullScreenAlarms);
      final starts = reminderStarts(event, nowUtc, zones)
          .take(repeatsAhead(event.recurrence?.frequency));
      for (final start in starts) {
        final key = reminderKey(event.id, start);
        if (acknowledged.contains(key)) continue;

        for (var i = 0; i < steps.length; i++) {
          final (kind, delay) = steps[i];
          final fireAt = start.add(delay);
          if (!fireAt.isAfter(nowUtc)) continue;
          reminders.add(Reminder(
            key: key,
            eventId: event.id,
            attempt: i,
            fireAt: fireAt,
            title: event.title,
            kind: kind,
          ));
        }
      }
    } on Object {
      continue;
    }
  }
  reminders.sort((a, b) => a.fireAt.compareTo(b.fireAt));
  return reminders.take(maxScheduledReminders).toList();
}

/// With full-screen alarms turned off, Very High reminds like High.
List<(ReminderKind, Duration)> _stepsFor(
  EventPriority? priority,
  bool fullScreenAlarms,
) {
  if (priority == EventPriority.veryHigh && fullScreenAlarms) {
    return const [
      (ReminderKind.alarm, Duration.zero),
      (ReminderKind.missed, alarmRingsFor),
    ];
  }
  if (priority == null || priority == EventPriority.normal) {
    return const [(ReminderKind.single, Duration.zero)];
  }
  return [
    for (var i = 0; i < attemptsWhenRepeating; i++)
      (ReminderKind.repeat, repeatEvery * i),
  ];
}

/// Reminder times from the current occurrence on. An occurrence stays current
/// for [repeatWindow] so its repeats are not dropped once it starts.
Iterable<DateTime> reminderStarts(
  Event event,
  DateTime now,
  TimeZoneService zones,
) =>
    upcomingOccurrences(event, now.subtract(repeatWindow), zones).map(
      (occurrence) =>
          occurrence.startUtc ??
          zones.toUtc(
            WallTime(occurrence.date, allDayReminderHour, 0),
            zones.deviceZoneId,
          ),
    );

DateTime? reminderStart(Event event, DateTime now, TimeZoneService zones) =>
    reminderStarts(event, now, zones).firstOrNull;

String reminderKey(String eventId, DateTime start) =>
    '$eventId@${start.millisecondsSinceEpoch}';

/// Key of the reminder that is repeating right now, or null.
String? ringingReminderKey(Event event, DateTime now, TimeZoneService zones) {
  if (event.isDone || !repeatsFor(event.priority)) return null;
  final start = reminderStart(event, now, zones);
  if (start == null) return null;
  final since = now.toUtc().difference(start);
  if (since.isNegative || since >= repeatWindow) return null;
  return reminderKey(event.id, start);
}
