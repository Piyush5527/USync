import 'dart:convert';

import '../../../core/time/calendar_date.dart';
import '../../../core/time/time_zone_service.dart';
import '../../events/domain/calendar_entries.dart';
import '../../events/domain/event.dart';
import '../../events/domain/next_occurrence.dart';
import '../../reminders/domain/reminder_planner.dart';

/// Keeps the stored data small; the soonest entries are kept.
const _maxItems = 300;

/// How far ahead repeating tasks are listed.
const _seriesDays = 62;

/// Repeats of one task the to-do widget knows: a month of a daily one, and
/// far enough ahead that a monthly one is always there.
const _repeatsPerTask = 31;
const _maxDatedTodos = 500;
const _maxUndatedTodos = 100;

/// When a one-off task is due on this device: its day, and the minute of the
/// day if it is timed. Both null for a to-do.
(CalendarDate?, int?) taskTime(Event event, TimeZoneService zones) {
  switch (event.when) {
    case UndatedWhen():
      return (null, null);
    case AllDayWhen(:final date):
      return (date, null);
    case TimedWhen(:final startUtc):
      final wall = zones.toWallTime(startUtc, zones.deviceZoneId);
      return (wall.date, wall.hour * 60 + wall.minute);
  }
}

/// What the home-screen widget draws: everything from the first of this month
/// for a year, so it stays right without the app being opened.
/// Level 0 is an occasion, 1 to 3 is normal to very high.
String buildWidgetPayload(
  List<Event> events,
  CalendarDate today,
  TimeZoneService zones,
) {
  final days = entriesBetween(
    events,
    CalendarDate(today.year, today.month, 1),
    CalendarDate(today.year + 1, today.month, 1),
    zones,
  );
  // Daily repeats would otherwise use up the space.
  final horizon = CalendarDate.fromDateTime(
      DateTime.utc(today.year, today.month, today.day + _seriesDays));
  final items = <Map<String, Object?>>[];
  for (final date in days.keys.toList()..sort()) {
    for (final entry in days[date]!) {
      if (entry.isDone) continue;
      if (entry.event.isSeries) {
        if (date.isBefore(today) || horizon.isBefore(date)) continue;
        // Done ahead of time covers every repeat up to then.
        final done = entry.event.doneThrough;
        if (done != null && !done.isBefore(date)) continue;
      }
      final startUtc = entry.occurrence.startUtc;
      final wall = startUtc == null
          ? null
          : zones.toWallTime(startUtc, zones.deviceZoneId);
      items.add({
        'id': entry.event.id,
        'date': date.toIso(),
        'minutes': wall == null ? null : wall.hour * 60 + wall.minute,
        'title': entry.event.title,
        'level': (entry.event.priority?.index ?? -1) + 1,
        if (entry.event.isFromGoogle) 'expires': true,
      });
    }
  }
  return jsonEncode({
    'items': items.take(_maxItems).toList(),
    'todos': _todos(events, today, zones),
  });
}

/// Undated to-dos and dated tasks still to do. The widget shows the ones due
/// on the day it is drawn, so some days ahead are included.
List<Map<String, Object?>> _todos(
  List<Event> events,
  CalendarDate today,
  TimeZoneService zones,
) {
  CalendarDate after(int days) => CalendarDate.fromDateTime(
      DateTime.utc(today.year, today.month, today.day + days));
  final dated = <Map<String, Object?>>[];
  final undated = <Event>[];

  Map<String, Object?> row(
    Event event, {
    CalendarDate? date,
    DateTime? startUtc,
    String? key,
  }) {
    final wall = startUtc == null
        ? null
        : zones.toWallTime(startUtc, zones.deviceZoneId);
    return {
      'id': event.id,
      'title': event.title,
      'date': date?.toIso(),
      'minutes': wall == null ? null : wall.hour * 60 + wall.minute,
      'level': (event.priority?.index ?? 0) + 1,
      'series': event.isSeries,
      'expires': event.isFromGoogle,
      'key': key,
    };
  }

  /// What the reminder for that time is filed under.
  String keyFor(Event event, CalendarDate date, DateTime? startUtc) =>
      reminderKey(
        event.id,
        startUtc ??
            zones.toUtc(
              WallTime(date, allDayReminderHour, 0),
              zones.deviceZoneId,
            ),
      );

  for (final event in events) {
    if (event.isDeleted ||
        event.isDone ||
        event.category != EventCategory.event) {
      continue;
    }
    if (event.isUndated) {
      undated.add(event);
    } else if (event.isSeries) {
      final midnight = zones.toUtc(WallTime(today, 0, 0), zones.deviceZoneId);
      for (final next in upcomingOccurrences(event, midnight, zones)
          .take(_repeatsPerTask)) {
        dated.add(row(
          event,
          date: next.date,
          startUtc: next.startUtc,
          key: keyFor(event, next.date, next.startUtc),
        ));
      }
    } else {
      final startUtc = switch (event.when) {
        TimedWhen(:final startUtc) => startUtc,
        _ => null,
      };
      final date = taskTime(event, zones).$1!;
      // A past meeting from Google is not something left to do.
      if (event.isFromGoogle && date.isBefore(today)) continue;
      if (after(_seriesDays).isBefore(date)) continue;
      dated.add(row(
        event,
        date: date,
        startUtc: startUtc,
        key: keyFor(event, date, startUtc),
      ));
    }
  }

  int order(Map<String, Object?> a, Map<String, Object?> b) {
    final byDate = (a['date']! as String).compareTo(b['date']! as String);
    if (byDate != 0) return byDate;
    return ((a['minutes'] ?? -1) as int).compareTo((b['minutes'] ?? -1) as int);
  }

  dated.sort(order);
  undated.sort((a, b) => b.createdAt.compareTo(a.createdAt));
  return [
    ...dated.take(_maxDatedTodos),
    for (final event in undated.take(_maxUndatedTodos)) row(event),
  ];
}
