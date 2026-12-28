import 'package:flutter/foundation.dart';

import '../../../core/time/calendar_date.dart';
import '../../../core/time/time_zone_service.dart';
import '../domain/event.dart';

/// What "Notify me" holds while an item is being edited.
@immutable
class ReminderDraft {
  const ReminderDraft({
    required this.date,
    required this.hour,
    required this.minute,
    required this.allDay,
    required this.zone,
    this.repeat,
    this.priority = EventPriority.normal,
  });

  /// The next full hour, today unless a day is given.
  factory ReminderDraft.startingAt(
    DateTime now,
    TimeZoneService zones, {
    CalendarDate? date,
    bool occasion = false,
  }) {
    final wall = zones.toWallTime(now, zones.deviceZoneId);
    var day = date ?? wall.date;
    if (!occasion && !wall.date.isBefore(day)) {
      // Late in the evening, the next full hour is tomorrow.
      day = wall.hour == 23
          ? CalendarDate.fromDateTime(
              DateTime.utc(wall.date.year, wall.date.month, wall.date.day + 1))
          : wall.date;
    }
    return ReminderDraft(
      date: day,
      hour: (wall.hour + 1) % 24,
      minute: 0,
      allDay: occasion,
      zone: zones.deviceZoneId,
      repeat: occasion ? RecurrenceFrequency.yearly : null,
    );
  }

  /// Null for a to-do with no date.
  static ReminderDraft? of(Event event, TimeZoneService zones) {
    final repeat = event.recurrence?.frequency;
    final priority = event.priority ?? EventPriority.normal;
    switch (event.when) {
      case UndatedWhen():
        return null;
      case AllDayWhen(:final date):
        return ReminderDraft(
          date: date,
          hour: 9,
          minute: 0,
          allDay: true,
          zone: zones.deviceZoneId,
          repeat: repeat,
          priority: priority,
        );
      case TimedWhen(:final startUtc, :final timeZone):
        final wall = zones.toWallTime(startUtc, timeZone);
        return ReminderDraft(
          date: wall.date,
          hour: wall.hour,
          minute: wall.minute,
          allDay: false,
          zone: timeZone,
          repeat: repeat,
          priority: priority,
        );
    }
  }

  final CalendarDate date;
  final int hour;
  final int minute;
  final bool allDay;
  final String zone;
  final RecurrenceFrequency? repeat;
  final EventPriority priority;

  /// Repeating yearly is what makes something an occasion.
  bool get isOccasion => repeat == RecurrenceFrequency.yearly;

  ReminderDraft copyWith({
    CalendarDate? date,
    int? hour,
    int? minute,
    bool? allDay,
    String? zone,
    RecurrenceFrequency? Function()? repeat,
    EventPriority? priority,
  }) =>
      ReminderDraft(
        date: date ?? this.date,
        hour: hour ?? this.hour,
        minute: minute ?? this.minute,
        allDay: allDay ?? this.allDay,
        zone: zone ?? this.zone,
        repeat: repeat == null ? this.repeat : repeat(),
        priority: priority ?? this.priority,
      );
}

/// The item as it would be saved; without a reminder it is a plain to-do.
EventDraft draftFrom({
  required String title,
  required String description,
  required ReminderDraft? reminder,
  required TimeZoneService zones,
}) {
  if (reminder == null) {
    return EventDraft(
      title: title,
      description: description,
      category: EventCategory.event,
      priority: EventPriority.normal,
      when: const UndatedWhen(),
    );
  }
  final occasion = reminder.isOccasion;
  return EventDraft(
    title: title,
    description: description,
    category: occasion ? EventCategory.occasion : EventCategory.event,
    // A Normal occasion is stored without a priority, as before.
    priority: occasion && reminder.priority == EventPriority.normal
        ? null
        : reminder.priority,
    repeat: occasion ? null : reminder.repeat,
    when: reminder.allDay
        ? AllDayWhen(reminder.date)
        : TimedWhen(
            startUtc: zones.toUtc(
              WallTime(reminder.date, reminder.hour, reminder.minute),
              reminder.zone,
            ),
            timeZone: reminder.zone,
          ),
  );
}
