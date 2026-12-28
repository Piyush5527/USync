import 'package:flutter/foundation.dart';

import '../../../core/time/calendar_date.dart';
import '../../../core/time/time_zone_service.dart';
import 'event.dart';
import 'next_occurrence.dart';

@immutable
class ScheduledEvent {
  const ScheduledEvent(this.event, this.occurrence);

  final Event event;
  final Occurrence occurrence;
}

@immutable
class DayGroup {
  const DayGroup(this.date, this.items);

  final CalendarDate date;
  final List<ScheduledEvent> items;
}

@immutable
class TaskSchedule {
  const TaskSchedule({
    required this.upcoming,
    required this.past,
    this.done = const [],
    this.todos = const [],
  });

  /// To-dos with no date, newest first.
  final List<Event> todos;

  /// Grouped by day, soonest first.
  final List<DayGroup> upcoming;

  /// Most recent first, one flat list.
  final List<Event> past;

  /// Latest done first.
  final List<Event> done;

  bool get isEmpty =>
      todos.isEmpty && upcoming.isEmpty && past.isEmpty && done.isEmpty;
}

/// Occasions sorted by next occurrence.
List<ScheduledEvent> scheduleOccasions(
  List<Event> events,
  DateTime now,
  TimeZoneService zones,
) {
  final items = <ScheduledEvent>[];
  for (final event in events) {
    if (event.category != EventCategory.occasion) continue;
    final next = nextOccurrence(event, now, zones);
    if (next != null) items.add(ScheduledEvent(event, next));
  }
  items.sort(_byOccurrence);
  return items;
}

TaskSchedule scheduleTasks(
  List<Event> events,
  DateTime now,
  TimeZoneService zones,
) {
  final upcoming = <ScheduledEvent>[];
  final past = <Event>[];
  final done = <Event>[];
  final todos = <Event>[];
  for (final event in events) {
    if (event.category != EventCategory.event) continue;
    if (event.isDone) {
      done.add(event);
      continue;
    }
    if (event.isUndated) {
      todos.add(event);
      continue;
    }
    // A repeating task stays on today's repeat until it is done.
    final next = event.isSeries
        ? currentOccurrence(event, now, zones)
        : nextOccurrence(event, now, zones);
    if (next == null) {
      past.add(event);
    } else {
      upcoming.add(ScheduledEvent(event, next));
    }
  }
  upcoming.sort(_byOccurrence);
  past.sort((a, b) => _startKey(b).compareTo(_startKey(a)));

  final groups = <DayGroup>[];
  for (final item in upcoming) {
    if (groups.isNotEmpty && groups.last.date == item.occurrence.date) {
      groups.last.items.add(item);
    } else {
      groups.add(DayGroup(item.occurrence.date, [item]));
    }
  }
  done.sort((a, b) => b.completedAt!.compareTo(a.completedAt!));
  todos.sort((a, b) => b.createdAt.compareTo(a.createdAt));
  return TaskSchedule(upcoming: groups, past: past, done: done, todos: todos);
}

int _byOccurrence(ScheduledEvent a, ScheduledEvent b) {
  final byDate = a.occurrence.date.compareTo(b.occurrence.date);
  if (byDate != 0) return byDate;
  final aStart = a.occurrence.startUtc;
  final bStart = b.occurrence.startUtc;
  if (aStart == null && bStart == null) {
    return a.event.title.compareTo(b.event.title);
  }
  if (aStart == null) return -1;
  if (bStart == null) return 1;
  return aStart.compareTo(bStart);
}

DateTime _startKey(Event event) => switch (event.when) {
      UndatedWhen() => event.createdAt,
      TimedWhen(:final startUtc) => startUtc,
      AllDayWhen(:final date) => DateTime.utc(date.year, date.month, date.day),
    };
