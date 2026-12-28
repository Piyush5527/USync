import 'package:flutter/foundation.dart';

import '../../../core/time/calendar_date.dart';

/// Ids of events that came from Google Calendar start with this.
const googleEventPrefix = 'gcal_';

enum EventCategory { occasion, event }

enum EventPriority { normal, high, veryHigh }

enum EventScope { personal }

enum RecurrenceFrequency { daily, weekly, monthly, yearly }

@immutable
class RecurrenceRule {
  const RecurrenceRule(this.frequency);

  static const yearly = RecurrenceRule(RecurrenceFrequency.yearly);

  final RecurrenceFrequency frequency;

  String get rrule => 'FREQ=${frequency.name.toUpperCase()}';

  static RecurrenceRule? tryParse(String? rrule) {
    for (final frequency in RecurrenceFrequency.values) {
      final rule = RecurrenceRule(frequency);
      if (rule.rrule == rrule) return rule;
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is RecurrenceRule && other.frequency == frequency;

  @override
  int get hashCode => frequency.hashCode;
}

/// When an event happens: a whole day, an instant in a named zone, or never
/// for a to-do with no date.
@immutable
sealed class EventWhen {
  const EventWhen();
}

/// A to-do with no date: no reminder and nothing on the calendar.
final class UndatedWhen extends EventWhen {
  const UndatedWhen();

  @override
  bool operator ==(Object other) => other is UndatedWhen;

  @override
  int get hashCode => 0;
}

final class AllDayWhen extends EventWhen {
  const AllDayWhen(this.date);

  final CalendarDate date;

  @override
  bool operator ==(Object other) => other is AllDayWhen && other.date == date;

  @override
  int get hashCode => date.hashCode;
}

final class TimedWhen extends EventWhen {
  const TimedWhen({required this.startUtc, required this.timeZone});

  final DateTime startUtc;
  final String timeZone;

  @override
  bool operator ==(Object other) =>
      other is TimedWhen &&
      other.startUtc == startUtc &&
      other.timeZone == timeZone;

  @override
  int get hashCode => Object.hash(startUtc, timeZone);
}

@immutable
class Event {
  const Event({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.priority,
    required this.when,
    required this.recurrence,
    required this.scope,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.completedAt,
    this.doneThrough,
  });

  final String id;
  final String title;
  final String description;
  final EventCategory category;
  final EventPriority? priority;
  final EventWhen when;
  final RecurrenceRule? recurrence;
  final EventScope scope;
  final String createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  /// When a task was marked done, or a repeating one was ended. Occasions are
  /// never done.
  final DateTime? completedAt;

  /// The date of the latest repeat marked done on its own.
  final CalendarDate? doneThrough;

  bool get isDeleted => deletedAt != null;

  bool get isDone => completedAt != null;

  bool get isFromGoogle => id.startsWith(googleEventPrefix);

  bool get isRecurring => recurrence != null;

  bool get isUndated => when is UndatedWhen;

  /// A repeating task, which can be done one time or ended altogether.
  bool get isSeries => isRecurring && category == EventCategory.event;

  Event markDeleted(DateTime at) => _copy(
        updatedAt: at,
        deletedAt: at,
        completedAt: completedAt,
        doneThrough: doneThrough,
      );

  /// Done at [at], or not done when [done] is false.
  Event markDone(bool done, DateTime at) => _copy(
        updatedAt: at,
        deletedAt: deletedAt,
        completedAt: done ? at : null,
        doneThrough: doneThrough,
      );

  /// Repeats up to [date] are done; null takes that back.
  Event markDoneThrough(CalendarDate? date, DateTime at) => _copy(
        updatedAt: at,
        deletedAt: deletedAt,
        completedAt: completedAt,
        doneThrough: date,
      );

  Event _copy({
    required DateTime updatedAt,
    required DateTime? deletedAt,
    required DateTime? completedAt,
    required CalendarDate? doneThrough,
  }) =>
      Event(
        id: id,
        title: title,
        description: description,
        category: category,
        priority: priority,
        when: when,
        recurrence: recurrence,
        scope: scope,
        createdBy: createdBy,
        createdAt: createdAt,
        updatedAt: updatedAt,
        deletedAt: deletedAt,
        completedAt: completedAt,
        doneThrough: doneThrough,
      );
}

/// User input for creating or editing an event, before validation.
@immutable
class EventDraft {
  const EventDraft({
    required this.title,
    required this.description,
    required this.category,
    required this.priority,
    required this.when,
    this.repeat,
  });

  final String title;
  final String description;
  final EventCategory category;
  final EventPriority? priority;
  final EventWhen when;

  /// For tasks only; occasions always repeat yearly.
  final RecurrenceFrequency? repeat;

  RecurrenceRule? get recurrence {
    if (category == EventCategory.occasion) return RecurrenceRule.yearly;
    final every = repeat;
    return every == null || when is UndatedWhen ? null : RecurrenceRule(every);
  }
}
