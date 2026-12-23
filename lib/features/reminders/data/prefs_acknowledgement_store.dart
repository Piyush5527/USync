import 'package:shared_preferences/shared_preferences.dart';

import '../domain/reminder_scheduler.dart';

/// Uses the uncached API because the Done button writes from a background
/// isolate.
class PrefsAcknowledgementStore implements AcknowledgementStore {
  PrefsAcknowledgementStore([SharedPreferencesAsync? prefs])
      : _prefs = prefs ?? SharedPreferencesAsync();

  static const _key = 'reminders.acknowledged';
  static const _keepFor = Duration(days: 2);

  final SharedPreferencesAsync _prefs;

  @override
  Future<Set<String>> load() async => {...?await _prefs.getStringList(_key)};

  @override
  Future<void> add(String key) async {
    final oldest = DateTime.now().subtract(_keepFor).millisecondsSinceEpoch;
    final kept = (await load()).where((k) {
      final at = int.tryParse(k.split('@').last);
      return at != null && at >= oldest;
    });
    await _prefs.setStringList(_key, [...kept, key]);
  }
}
