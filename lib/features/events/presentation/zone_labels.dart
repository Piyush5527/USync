import '../../../core/time/time_zone_service.dart';

/// `Europe/London (UTC+01:00)`, with the offset in force at [at].
String zoneLabel(TimeZoneService zones, String zoneId, DateTime at) {
  final wall = zones.toWallTime(at, zoneId);
  final shifted = DateTime.utc(
      wall.date.year, wall.date.month, wall.date.day, wall.hour, wall.minute);
  final utc = at.toUtc();
  final minutes = shifted
      .difference(
          DateTime.utc(utc.year, utc.month, utc.day, utc.hour, utc.minute))
      .inMinutes;
  final sign = minutes < 0 ? '-' : '+';
  final hours = (minutes.abs() ~/ 60).toString().padLeft(2, '0');
  final rest = (minutes.abs() % 60).toString().padLeft(2, '0');
  return '${zoneId.replaceAll('_', ' ')} (UTC$sign$hours:$rest)';
}
