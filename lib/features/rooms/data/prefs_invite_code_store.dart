import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/time/clock.dart';
import '../domain/invite_code_store.dart';

/// Kept in the app's private storage. Expired codes are dropped on save.
class PrefsInviteCodeStore implements InviteCodeStore {
  const PrefsInviteCodeStore(this._prefs, this._clock);

  static const _key = 'rooms.inviteCodes';

  final SharedPreferences _prefs;
  final Clock _clock;

  Map<String, dynamic> _load() =>
      jsonDecode(_prefs.getString(_key) ?? '{}') as Map<String, dynamic>;

  Future<void> _store(Map<String, dynamic> codes) =>
      _prefs.setString(_key, jsonEncode(codes));

  @override
  String? codeFor(String inviteId) =>
      (_load()[inviteId] as Map<String, dynamic>?)?['code'] as String?;

  @override
  Future<void> save(String inviteId, String code, DateTime expiresAt) {
    final now = _clock.now().millisecondsSinceEpoch;
    final codes = _load()
      ..removeWhere((_, v) => ((v as Map)['expiresAt'] as int) <= now);
    codes[inviteId] = {
      'code': code,
      'expiresAt': expiresAt.millisecondsSinceEpoch,
    };
    return _store(codes);
  }

  @override
  Future<void> remove(String inviteId) => _store(_load()..remove(inviteId));

  @override
  Future<void> clear() async => _prefs.remove(_key);
}
