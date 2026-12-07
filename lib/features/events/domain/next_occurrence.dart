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

/// First occurrence at or after [now], or null if a one-off event is over.
/// All-day items count as upcoming for the whole of their day.
Occurrence? nextOccurrence(Event event, DateTime now, TimeZoneService zones) {
  final nowUtc = now.toUtc();
  final today = zones.toWallTime(nowUtc, zones.deviceZoneId).date;

  switch (event.when) {
    case AllDayWhen(:final date):
      if (event.recurrence == null) {
        return date.isBefore(today) ? null : Occurrence(date: date);
      }
      var year = date.year > today.year ? date.year : today.year;
      var candidate = date.inYear(year);
      if (candidate.isBefore(today)) candidate = date.inYear(++year);
      return Occurrence(date: candidate);

    case TimedWhen(:final startUtc, :final timeZone):
      if (event.recurrence == null) {
        return startUtc.isBefore(nowUtc) ? null : _timed(startUtc, zones);
      }
      final origin = zones.toWallTime(startUtc, timeZone);
      final nowInZone = zones.toWallTime(nowUtc, timeZone).date.year;
      var year = origin.date.year > nowInZone ? origin.date.year : nowInZone;
      var candidate =
          zones.toUtc(origin.withDate(origin.date.inYear(year)), timeZone);
      if (candidate.isBefore(nowUtc)) {
        candidate = zones.toUtc(
            origin.withDate(origin.date.inYear(year + 1)), timeZone);
      }
      return _timed(candidate, zones);
  }
}

Occurrence _timed(DateTime startUtc, TimeZoneService zones) => Occurrence(
      date: zones.toWallTime(startUtc, zones.deviceZoneId).date,
      startUtc: startUtc,
    );
