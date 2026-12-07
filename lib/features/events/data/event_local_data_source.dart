import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/errors/failure.dart';

typedef JsonMap = Map<String, dynamic>;

abstract interface class EventLocalDataSource {
  Future<List<JsonMap>> readAll(String uid);

  Future<void> writeAll(String uid, List<JsonMap> events);
}

class SharedPrefsEventLocalDataSource implements EventLocalDataSource {
  const SharedPrefsEventLocalDataSource(this._prefs);

  final SharedPreferences _prefs;

  static String _key(String uid) => 'events_v1_$uid';

  @override
  Future<List<JsonMap>> readAll(String uid) async {
    final raw = _prefs.getString(_key(uid));
    if (raw == null) return const [];
    try {
      return (jsonDecode(raw) as List).cast<JsonMap>();
    } on Object {
      throw const StorageFailure();
    }
  }

  @override
  Future<void> writeAll(String uid, List<JsonMap> events) async {
    final saved = await _prefs.setString(_key(uid), jsonEncode(events));
    if (!saved) throw const StorageFailure();
  }
}

class InMemoryEventLocalDataSource implements EventLocalDataSource {
  final _store = <String, List<JsonMap>>{};

  @override
  Future<List<JsonMap>> readAll(String uid) async =>
      List.of(_store[uid] ?? const []);

  @override
  Future<void> writeAll(String uid, List<JsonMap> events) async =>
      _store[uid] = List.of(events);
}
