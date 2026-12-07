import 'package:flutter_test/flutter_test.dart';
import 'package:usync/core/time/calendar_date.dart';

void main() {
  test('parse and toIso round trip', () {
    expect(CalendarDate.parse('2026-02-09').toIso(), '2026-02-09');
  });

  test('parse rejects impossible dates', () {
    expect(() => CalendarDate.parse('2026-02-30'), throwsFormatException);
    expect(() => CalendarDate.parse('2026-13-01'), throwsFormatException);
    expect(() => CalendarDate.parse('nope'), throwsFormatException);
  });

  test('Feb 29 falls back to Feb 28 in non-leap years', () {
    const leapDay = CalendarDate(2000, 2, 29);
    expect(leapDay.inYear(2027), const CalendarDate(2027, 2, 28));
    expect(leapDay.inYear(2028), const CalendarDate(2028, 2, 29));
    expect(leapDay.inYear(2100), const CalendarDate(2100, 2, 28));
  });

  test('daysUntil counts calendar days across a year boundary', () {
    expect(
        const CalendarDate(2026, 12, 30)
            .daysUntil(const CalendarDate(2027, 1, 2)),
        3);
    expect(
        const CalendarDate(2026, 12, 6)
            .daysUntil(const CalendarDate(2026, 12, 5)),
        -1);
  });
}
