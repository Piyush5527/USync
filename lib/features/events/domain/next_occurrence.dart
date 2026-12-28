import 'package:flutter/foundation.dart';

import '../../../core/time/calendar_date.dart';
import '../../../core/time/time_zone_service.dart';
import 'event.dart';

/// A concrete occurrence of an event. [date] is the date on the device
/// calendar; [startUtc] is set for timed events only.
@immutable
class Occurrence {
  const Occurrence({required this.date, this.startUtc});

  final CalendarDate date;
  final DateTime? startUtc;
}

/// Dates of something repeating from [first], beginning shortly before [from]
/// and never ending. A month without that day uses its last one.
Iterable<CalendarDate> repeatDates(
  CalendarDate first,
  RecurrenceFrequency every,
  CalendarDate from,
) sync* {
  CalendarDate after(int days) => CalendarDate.fromDateTime(
      DateTime.utc(first.year, first.month, first.day + days));
  CalendarDate nth(int n) {
    switch (every) {
      case RecurrenceFrequency.daily:
        return after(n);
      case RecurrenceFrequency.weekly:
        return after(n * 7);
      case RecurrenceFrequency.monthly:
        final month = DateTime.utc(first.year, first.month + n);
        final length = CalendarDate.daysInMonth(month.year, month.month);
        return CalendarDate(
            month.year, month.month, first.day > length ? length : first.day);
      case RecurrenceFrequency.yearly:
        return first.inYear(first.year + n);
    }
  }

  var n = switch (every) {
        RecurrenceFrequency.daily => first.daysUntil(from),
        RecurrenceFrequency.weekly => first.daysUntil(from) ~/ 7,
        RecurrenceFrequency.monthly =>
          (from.year - first.year) * 12 + from.month - first.month,
        RecurrenceFrequency.yearly => from.year - first.year,
      } -
      2;
  if (n < 0) n = 0;
  while (true) {
    yield nth(n++);
  }
}

/// Occurrences from [now] on, soonest first, without the repeats marked done.
/// All-day items count as upcoming for the whole of their day.
Iterable<Occurrence> upcomingOccurrences(
  Event event,
  DateTime now,
  TimeZoneService zones,
) sync* {
  final nowUtc = now.toUtc();
  final every = event.recurrence?.frequency;
  final done = event.doneThrough;
  bool isDone(CalendarDate date) => done != null && !done.isBefore(date);

  switch (event.when) {
    case UndatedWhen():
      return;
    case AllDayWhen(:final date):
      final today = zones.toWallTime(nowUtc, zones.deviceZoneId).date;
      if (every == null) {
        if (!date.isBefore(today)) yield Occurrence(date: date);
        return;
      }
      for (final next in repeatDates(date, every, today)) {
        if (!next.isBefore(today) && !isDone(next)) {
          yield Occurrence(date: next);
        }
      }
    case TimedWhen(:final startUtc, :final timeZone):
      if (every == null) {
        if (!startUtc.isBefore(nowUtc)) yield _timed(startUtc, zones);
        return;
      }
      // The clock time stays the same in the event's zone.
      final origin = zones.toWallTime(startUtc, timeZone);
      final from = zones.toWallTime(nowUtc, timeZone).date;
      for (final next in repeatDates(origin.date, every, from)) {
        final utc = zones.toUtc(origin.withDate(next), timeZone);
        if (utc.isBefore(nowUtc)) continue;
        final occurrence = _timed(utc, zones);
        if (!isDone(occurrence.date)) yield occurrence;
      }
  }
}

/// First occurrence at or after [now], or null if there is none.
Occurrence? nextOccurrence(Event event, DateTime now, TimeZoneService zones) =>
    upcomingOccurrences(event, now, zones).firstOrNull;

/// The repeat a "Done" applies to: today's even if its time has passed,
/// else the next one.
Occurrence? currentOccurrence(
    Event event, DateTime now, TimeZoneService zones) {
  final today = zones.toWallTime(now.toUtc(), zones.deviceZoneId).date;
  return nextOccurrence(
    event,
    zones.toUtc(WallTime(today, 0, 0), zones.deviceZoneId),
    zones,
  );
}

Occurrence _timed(DateTime startUtc, TimeZoneService zones) => Occurrence(
      date: zones.toWallTime(startUtc, zones.deviceZoneId).date,
      startUtc: startUtc,
    );
