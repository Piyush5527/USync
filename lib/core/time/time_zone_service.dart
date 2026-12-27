import 'package:flutter_timezone/flutter_timezone.dart';
// latest_all keeps old names such as Asia/Calcutta, which devices still report.
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'calendar_date.dart';

abstract interface class TimeZoneService {
  /// IANA id of the device zone, for example `Asia/Kolkata`.
  String get deviceZoneId;

  bool isValidZone(String zoneId);

  /// Every zone that can be chosen.
  List<String> get zoneIds;

  WallTime toWallTime(DateTime utc, String zoneId);

  DateTime toUtc(WallTime wallTime, String zoneId);
}

class TzTimeZoneService implements TimeZoneService {
  /// Loads the tz database; falls back to UTC if the device zone is unknown.
  TzTimeZoneService(String deviceZoneId)
      : deviceZoneId = _resolve(deviceZoneId);

  static Future<TzTimeZoneService> fromDevice() async {
    var zone = 'UTC';
    try {
      zone = await FlutterTimezone.getLocalTimezone();
    } catch (_) {}
    return TzTimeZoneService(zone);
  }

  static String _resolve(String zoneId) {
    tzdata.initializeTimeZones();
    try {
      tz.getLocation(zoneId);
      return zoneId;
    } catch (_) {
      return 'UTC';
    }
  }

  @override
  final String deviceZoneId;

  @override
  List<String> get zoneIds => tz.timeZoneDatabase.locations.keys
      .where((id) => id.contains('/') || id == 'UTC')
      .toList()
    ..sort();

  @override
  bool isValidZone(String zoneId) {
    try {
      tz.getLocation(zoneId);
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  WallTime toWallTime(DateTime utc, String zoneId) {
    final local = tz.TZDateTime.from(utc, tz.getLocation(zoneId));
    return WallTime(CalendarDate.fromDateTime(local), local.hour, local.minute);
  }

  @override
  DateTime toUtc(WallTime wallTime, String zoneId) {
    final d = wallTime.date;
    return tz.TZDateTime(tz.getLocation(zoneId), d.year, d.month, d.day,
            wallTime.hour, wallTime.minute)
        .toUtc();
  }
}
