import 'dart:convert';

import '../../../core/time/calendar_date.dart';
import '../../../core/time/time_zone_service.dart';
import '../../events/domain/calendar_entries.dart';
import '../../events/domain/event.dart';

/// Keeps the stored data small; the soonest entries are kept.
const _maxItems = 300;

/// How far ahead repeating tasks are listed.
const _seriesDays = 62;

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
      if (entry.event.isSeries &&
          (date.isBefore(today) || horizon.isBefore(date))) {
        continue;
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
      });
    }
  }
  return jsonEncode({'items': items.take(_maxItems).toList()});
}
