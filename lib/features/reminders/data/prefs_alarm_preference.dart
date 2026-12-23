import 'package:shared_preferences/shared_preferences.dart';

import '../domain/reminder_scheduler.dart';

class PrefsAlarmPreference implements AlarmPreference {
  const PrefsAlarmPreference(this._prefs);

  static const _key = 'reminders.fullScreenAlarms';

  final SharedPreferences _prefs;

  @override
  bool get fullScreenAlarms => _prefs.getBool(_key) ?? true;

  @override
  Future<void> setFullScreenAlarms(bool on) async => _prefs.setBool(_key, on);
}
