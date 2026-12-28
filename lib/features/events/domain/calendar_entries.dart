import 'package:flutter/foundation.dart';

import '../../../core/time/calendar_date.dart';
import '../../../core/time/time_zone_service.dart';
import 'event.dart';
import 'next_occurrence.dart';

/// An event on one particular day.
@immutable
class CalendarEntry {
  const CalendarEntry(this.event, this.occurrence);

  final Event event;
  final Occurrence occurrence;

  bool get isDone => event.isDone || occurrence.date == event.doneThrough;
}

/// Everything on the days [from] to [to], past or future. Repeating events
/// appear each time, starting with their first date and stopping when ended.
/// Each day lists all-day items first, then by time.
Map<CalendarDate, List<CalendarEntry>> entriesBetween(
  Iterable<Event> events,
  CalendarDate from,
  CalendarDate to,
  TimeZoneService zones,
) {
  final days = <CalendarDate, List<CalendarEntry>>{};

  void add(Event event, CalendarDate date, [DateTime? startUtc]) {
    if (date.isBefore(from) || to.isBefore(date)) return;
    (days[date] ??= [])
        .add(CalendarEntry(event, Occurrence(date: date, startUtc: startUtc)));
  }

  CalendarDate onDevice(DateTime utc) =>
      zones.toWallTime(utc, zones.deviceZoneId).date;

  for (final event in events) {
    if (event.isDeleted) continue;
    final every = event.recurrence?.frequency;
    final ended = event.isSeries && event.completedAt != null
        ? onDevice(event.completedAt!)
        : null;
    bool past(CalendarDate date) =>
        to.isBefore(date) || (ended != null && ended.isBefore(date));

    switch (event.when) {
      case UndatedWhen():
        continue;
      case AllDayWhen(:final date):
        if (every == null) {
          add(event, date);
          continue;
        }
        for (final next in repeatDates(date, every, from)) {
          if (past(next)) break;
          add(event, next);
        }
      case TimedWhen(:final startUtc, :final timeZone):
        if (every == null) {
          add(event, onDevice(startUtc), startUtc);
          continue;
        }
        final origin = zones.toWallTime(startUtc, timeZone);
        for (final next in repeatDates(origin.date, every, from)) {
          final utc = zones.toUtc(origin.withDate(next), timeZone);
          // The zones can disagree about the date by a day.
          final date = onDevice(utc);
          if (past(date)) break;
          add(event, date, utc);
        }
    }
  }

  for (final entries in days.values) {
    entries.sort((a, b) {
      final first = a.occurrence.startUtc, second = b.occurrence.startUtc;
      if (first == null || second == null) {
        if (first != null) return 1;
        if (second != null) return -1;
        return a.event.title.compareTo(b.event.title);
      }
      return first.compareTo(second);
    });
  }
  return days;
}
