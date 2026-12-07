import 'package:usync/core/time/calendar_date.dart';
import 'package:usync/core/time/clock.dart';
import 'package:usync/core/time/time_zone_service.dart';
import 'package:usync/core/utils/id_generator.dart';
import 'package:usync/features/events/domain/event.dart';

class FixedClock implements Clock {
  FixedClock(this.value);

  DateTime value;

  @override
  DateTime now() => value;
}

class SequentialIdGenerator implements IdGenerator {
  int _next = 1;

  @override
  String next() => 'id-${_next++}';
}

/// Fixed "now": 2026-12-06 10:00 UTC (15:30 in Asia/Kolkata).
final testNow = DateTime.utc(2026, 12, 6, 10);

TimeZoneService testZones([String deviceZone = 'Asia/Kolkata']) =>
    TzTimeZoneService(deviceZone);

Event makeEvent({
  String id = 'e1',
  String title = 'Title',
  EventCategory category = EventCategory.event,
  EventPriority? priority,
  EventWhen? when,
  String uid = 'u1',
  DateTime? deletedAt,
}) {
  return Event(
    id: id,
    title: title,
    description: '',
    category: category,
    priority: category == EventCategory.event
        ? (priority ?? EventPriority.normal)
        : null,
    when: when ?? const AllDayWhen(CalendarDate(2026, 12, 20)),
    recurrence:
        category == EventCategory.occasion ? RecurrenceRule.yearly : null,
    scope: EventScope.personal,
    createdBy: uid,
    createdAt: testNow,
    updatedAt: testNow,
    deletedAt: deletedAt,
  );
}
