import 'package:flutter/foundation.dart';

/// A date without time or zone (for all-day items).
@immutable
class CalendarDate implements Comparable<CalendarDate> {
  const CalendarDate(this.year, this.month, this.day);

  factory CalendarDate.fromDateTime(DateTime value) =>
      CalendarDate(value.year, value.month, value.day);

  factory CalendarDate.parse(String iso) {
    final parts = iso.split('-');
    if (parts.length != 3) throw FormatException('Invalid date', iso);
    final year = int.parse(parts[0]);
    final month = int.parse(parts[1]);
    final day = int.parse(parts[2]);
    if (month < 1 || month > 12 || day < 1 || day > daysInMonth(year, month)) {
      throw FormatException('Invalid date', iso);
    }
    return CalendarDate(year, month, day);
  }

  final int year;
  final int month;
  final int day;

  static bool isLeapYear(int year) =>
      (year % 4 == 0 && year % 100 != 0) || year % 400 == 0;

  static int daysInMonth(int year, int month) =>
      DateTime.utc(year, month + 1, 0).day;

  /// Same month/day in [year]; Feb 29 falls back to Feb 28 in non-leap years.
  CalendarDate inYear(int year) =>
      CalendarDate(year, month, day.clamp(1, daysInMonth(year, month)));

  int daysUntil(CalendarDate other) => other._asUtc.difference(_asUtc).inDays;

  DateTime get _asUtc => DateTime.utc(year, month, day);

  String toIso() => '${year.toString().padLeft(4, '0')}-'
      '${month.toString().padLeft(2, '0')}-'
      '${day.toString().padLeft(2, '0')}';

  @override
  int compareTo(CalendarDate other) => _asUtc.compareTo(other._asUtc);

  bool isBefore(CalendarDate other) => compareTo(other) < 0;

  @override
  bool operator ==(Object other) =>
      other is CalendarDate &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => toIso();
}

/// A clock reading on a calendar date, with no zone attached.
@immutable
class WallTime {
  const WallTime(this.date, this.hour, this.minute);

  final CalendarDate date;
  final int hour;
  final int minute;

  WallTime withDate(CalendarDate value) => WallTime(value, hour, minute);

  @override
  bool operator ==(Object other) =>
      other is WallTime &&
      other.date == date &&
      other.hour == hour &&
      other.minute == minute;

  @override
  int get hashCode => Object.hash(date, hour, minute);

  @override
  String toString() => '$date ${hour.toString().padLeft(2, '0')}:'
      '${minute.toString().padLeft(2, '0')}';
}
