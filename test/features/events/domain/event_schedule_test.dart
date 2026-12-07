import 'package:flutter_test/flutter_test.dart';
import 'package:usync/core/time/calendar_date.dart';
import 'package:usync/features/events/domain/event.dart';
import 'package:usync/features/events/domain/event_schedule.dart';

import '../../../helpers/fakes.dart';

void main() {
  final zones = testZones();

  Event task(String id, CalendarDate date, {DateTime? at}) => makeEvent(
        id: id,
        title: id,
        when: at == null
            ? AllDayWhen(date)
            : TimedWhen(startUtc: at, timeZone: 'Asia/Kolkata'),
      );

  test('occasions are sorted by next occurrence and ignore tasks', () {
    final events = [
      makeEvent(
          id: 'late',
          category: EventCategory.occasion,
          when: const AllDayWhen(CalendarDate(1990, 12, 30))),
      makeEvent(
          id: 'soon',
          category: EventCategory.occasion,
          when: const AllDayWhen(CalendarDate(1985, 12, 10))),
      makeEvent(
          id: 'wrapped',
          category: EventCategory.occasion,
          when: const AllDayWhen(CalendarDate(1980, 1, 5))),
      task('task', const CalendarDate(2026, 12, 8)),
    ];
    final result = scheduleOccasions(events, testNow, zones);
    expect(result.map((e) => e.event.id), ['soon', 'late', 'wrapped']);
  });

  test('tasks are grouped by day, ordered by time, with past separated', () {
    final events = [
      task('next-week', const CalendarDate(2026, 12, 13)),
      task('afternoon', const CalendarDate(2026, 12, 6),
          at: DateTime.utc(2026, 12, 6, 12)),
      task('all-day', const CalendarDate(2026, 12, 6)),
      task('morning-gone', const CalendarDate(2026, 12, 6),
          at: DateTime.utc(2026, 12, 6, 3)),
      task('old', const CalendarDate(2026, 11, 1)),
    ];
    final schedule = scheduleTasks(events, testNow, zones);

    expect(schedule.upcoming.map((g) => g.date), [
      const CalendarDate(2026, 12, 6),
      const CalendarDate(2026, 12, 13),
    ]);
    expect(schedule.upcoming.first.items.map((e) => e.event.id),
        ['all-day', 'afternoon']);
    expect(schedule.past.map((e) => e.id), ['morning-gone', 'old']);
    expect(schedule.isEmpty, isFalse);
  });

  test('empty input gives an empty schedule', () {
    expect(scheduleTasks(const [], testNow, zones).isEmpty, isTrue);
    expect(scheduleOccasions(const [], testNow, zones), isEmpty);
  });
}
