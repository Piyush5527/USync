import 'package:flutter_test/flutter_test.dart';
import 'package:usync/core/time/calendar_date.dart';
import 'package:usync/features/events/domain/event.dart';
import 'package:usync/features/events/domain/next_occurrence.dart';

import '../../../helpers/fakes.dart';

void main() {
  final zones = testZones();

  Event occasion(CalendarDate date) =>
      makeEvent(category: EventCategory.occasion, when: AllDayWhen(date));

  group('all-day occasions', () {
    test('later this year', () {
      final next = nextOccurrence(
          occasion(const CalendarDate(1990, 12, 25)), testNow, zones);
      expect(next!.date, const CalendarDate(2026, 12, 25));
      expect(next.startUtc, isNull);
    });

    test('today still counts as upcoming', () {
      final next = nextOccurrence(
          occasion(const CalendarDate(1990, 12, 6)), testNow, zones);
      expect(next!.date, const CalendarDate(2026, 12, 6));
    });

    test('earlier this year rolls to next year', () {
      final next = nextOccurrence(
          occasion(const CalendarDate(1990, 12, 5)), testNow, zones);
      expect(next!.date, const CalendarDate(2027, 12, 5));
    });

    test('never before the original date', () {
      final next = nextOccurrence(
          occasion(const CalendarDate(2030, 3, 1)), testNow, zones);
      expect(next!.date, const CalendarDate(2030, 3, 1));
    });

    test('Feb 29 uses Feb 28 until the next leap year', () {
      final leap = occasion(const CalendarDate(2000, 2, 29));
      expect(nextOccurrence(leap, testNow, zones)!.date,
          const CalendarDate(2027, 2, 28));
      expect(
        nextOccurrence(leap, DateTime.utc(2027, 12, 6), zones)!.date,
        const CalendarDate(2028, 2, 29),
      );
    });

    test('uses the device date, not the UTC date', () {
      final lateUtc =
          DateTime.utc(2026, 12, 5, 20); // 01:30 on Dec 6 in Kolkata
      final next = nextOccurrence(
          occasion(const CalendarDate(1990, 12, 6)), lateUtc, zones);
      expect(next!.date, const CalendarDate(2026, 12, 6));
    });
  });

  group('one-off events', () {
    test('all-day: today counts, yesterday is over', () {
      final today =
          makeEvent(when: const AllDayWhen(CalendarDate(2026, 12, 6)));
      final yesterday =
          makeEvent(when: const AllDayWhen(CalendarDate(2026, 12, 5)));
      expect(nextOccurrence(today, testNow, zones), isNotNull);
      expect(nextOccurrence(yesterday, testNow, zones), isNull);
    });

    test('timed: future returns the instant, past is over', () {
      final future = makeEvent(
        when: TimedWhen(
            startUtc: DateTime.utc(2026, 12, 6, 12), timeZone: 'Asia/Kolkata'),
      );
      final past = makeEvent(
        when: TimedWhen(
            startUtc: DateTime.utc(2026, 12, 6, 9), timeZone: 'Asia/Kolkata'),
      );
      expect(nextOccurrence(future, testNow, zones)!.startUtc,
          DateTime.utc(2026, 12, 6, 12));
      expect(nextOccurrence(past, testNow, zones), isNull);
    });
  });

  group('timed yearly occasions keep local time across DST', () {
    Event timed(DateTime utc) => makeEvent(
          category: EventCategory.occasion,
          when: TimedWhen(startUtc: utc, timeZone: 'America/New_York'),
        );

    test('summer event stays 09:00 local', () {
      final next =
          nextOccurrence(timed(DateTime.utc(2020, 6, 15, 13)), testNow, zones);
      expect(next!.startUtc, DateTime.utc(2027, 6, 15, 13));
    });

    test('event set before DST ends shifts by an hour in UTC', () {
      // 2020-11-01 09:00 EST = 14:00Z; 2027-11-01 is still EDT = 13:00Z.
      final next =
          nextOccurrence(timed(DateTime.utc(2020, 11, 1, 14)), testNow, zones);
      expect(next!.startUtc, DateTime.utc(2027, 11, 1, 13));
    });

    test('occurrence later this year is found', () {
      final next =
          nextOccurrence(timed(DateTime.utc(2020, 12, 20, 14)), testNow, zones);
      expect(next!.startUtc, DateTime.utc(2026, 12, 20, 14));
    });
  });
}
