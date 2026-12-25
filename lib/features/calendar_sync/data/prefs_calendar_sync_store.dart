import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/calendar_sync_store.dart';

/// Kept in the app's private storage, per signed-in user.
class PrefsCalendarSyncStore implements CalendarSyncStore {
  const PrefsCalendarSyncStore(this._prefs);

  final SharedPreferences _prefs;

  String _connectionKey(String uid) => 'calendar.connection.$uid';

  String _linksKey(String uid) => 'calendar.links.$uid';

  @override
  CalendarConnection? connection(String uid) {
    final text = _prefs.getString(_connectionKey(uid));
    if (text == null) return null;
    final json = jsonDecode(text) as Map<String, dynamic>;
    final synced = json['lastSyncedAt'] as String?;
    return CalendarConnection(
      calendarId: json['calendarId'] as String,
      calendarName: json['calendarName'] as String,
      accountEmail: json['accountEmail'] as String,
      lastSyncedAt: synced == null ? null : DateTime.parse(synced),
    );
  }

  @override
  Map<String, SyncLink> links(String uid) {
    final text = _prefs.getString(_linksKey(uid));
    if (text == null) return {};
    return {
      for (final e in (jsonDecode(text) as Map<String, dynamic>).entries)
        e.key: SyncLink(
          (e.value as List).first as String,
          (e.value as List).last as String,
        ),
    };
  }

  @override
  Future<void> saveConnection(String uid, CalendarConnection connection) =>
      _prefs.setString(
        _connectionKey(uid),
        jsonEncode({
          'calendarId': connection.calendarId,
          'calendarName': connection.calendarName,
          'accountEmail': connection.accountEmail,
          'lastSyncedAt': connection.lastSyncedAt?.toIso8601String(),
        }),
      );

  @override
  Future<void> saveLinks(String uid, Map<String, SyncLink> links) =>
      _prefs.setString(
        _linksKey(uid),
        jsonEncode({
          for (final e in links.entries)
            e.key: [e.value.googleId, e.value.contentHash],
        }),
      );

  @override
  Future<void> clear(String uid) async {
    await _prefs.remove(_connectionKey(uid));
    await _prefs.remove(_linksKey(uid));
  }
}
