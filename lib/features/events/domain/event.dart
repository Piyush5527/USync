import 'package:flutter/foundation.dart';

import '../../../core/time/calendar_date.dart';

/// Ids of events that came from Google Calendar start with this.
const googleEventPrefix = 'gcal_';

enum EventCategory { occasion, event }

enum EventPriority { normal, high, veryHigh }

enum EventScope { personal }

enum RecurrenceFrequency { yearly }

@immutable
class RecurrenceRule {
  const RecurrenceRule(this.frequency);

  static const yearly = RecurrenceRule(RecurrenceFrequency.yearly);

  final RecurrenceFrequency frequency;

  String get rrule => switch (frequency) {
        RecurrenceFrequency.yearly => 'FREQ=YEARLY',
      };

  static RecurrenceRule? tryParse(String? rrule) => switch (rrule) {
        'FREQ=YEARLY' => yearly,
        _ => null,
      };

  @override
  bool operator ==(Object other) =>
      other is RecurrenceRule && other.frequency == frequency;

  @override
  int get hashCode => frequency.hashCode;
}

/// When an event happens: a whole day, or an instant in a named zone.
@immutable
sealed class EventWhen {
  const EventWhen();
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

  /// When a task was marked done; occasions are never done.
  final DateTime? completedAt;

  bool get isDeleted => deletedAt != null;

  bool get isDone => completedAt != null;

  bool get isFromGoogle => id.startsWith(googleEventPrefix);

  bool get isRecurring => recurrence != null;

  Event markDeleted(DateTime at) => Event(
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
        updatedAt: at,
        deletedAt: at,
        completedAt: completedAt,
      );

  /// Done at [at], or not done when [done] is false.
  Event markDone(bool done, DateTime at) => Event(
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
        updatedAt: at,
        deletedAt: deletedAt,
        completedAt: done ? at : null,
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
  });

  final String title;
  final String description;
  final EventCategory category;
  final EventPriority? priority;
  final EventWhen when;

  RecurrenceRule? get recurrence =>
      category == EventCategory.occasion ? RecurrenceRule.yearly : null;
}
