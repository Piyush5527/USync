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
}

/// Everything on the days [from] to [to], past or future. Yearly events
/// appear once a year, starting with their first date. Each day lists
/// all-day items first, then by time.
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

  for (final event in events) {
    if (event.isDeleted) continue;
    switch (event.when) {
      case AllDayWhen(:final date):
        if (!event.isRecurring) {
          add(event, date);
          continue;
        }
        for (var year = from.year; year <= to.year; year++) {
          if (year >= date.year) add(event, date.inYear(year));
        }
      case TimedWhen(:final startUtc, :final timeZone):
        CalendarDate onDevice(DateTime utc) =>
            zones.toWallTime(utc, zones.deviceZoneId).date;
        if (!event.isRecurring) {
          add(event, onDevice(startUtc), startUtc);
          continue;
        }
        final origin = zones.toWallTime(startUtc, timeZone);
        // A day either side: the zones can disagree about the date.
        for (var year = from.year - 1; year <= to.year + 1; year++) {
          if (year < origin.date.year) continue;
          final utc =
              zones.toUtc(origin.withDate(origin.date.inYear(year)), timeZone);
          add(event, onDevice(utc), utc);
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
