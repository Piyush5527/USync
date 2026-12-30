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

  /// Two quick ticks arrive together; each write waits for the one before.
  static Future<void> _last = Future.value();

  @override
  Future<Set<String>> load() async => {...?await _prefs.getStringList(_key)};

  @override
  Future<void> add(String key) => _queued(() => _add(key));

  @override
  Future<void> remove(String key) => _queued(() async {
        final keys = await load();
        if (keys.remove(key)) await _prefs.setStringList(_key, [...keys]);
      });

  Future<void> _queued(Future<void> Function() write) =>
      _last = _last.catchError((Object _) {}).then((_) => write());

  Future<void> _add(String key) async {
    final oldest = DateTime.now().subtract(_keepFor).millisecondsSinceEpoch;
    final kept = (await load()).where((k) {
      final at = int.tryParse(k.split('@').last);
      return at != null && at >= oldest;
    });
    await _prefs.setStringList(_key, [...kept, key]);
  }
}
