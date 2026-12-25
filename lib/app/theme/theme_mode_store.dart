import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The chosen light or dark mode, kept on this phone.
abstract interface class ThemeModeStore {
  ThemeMode load();

  Future<void> save(ThemeMode mode);
}

class PrefsThemeModeStore implements ThemeModeStore {
  const PrefsThemeModeStore(this._prefs);

  static const _key = 'theme.mode';

  final SharedPreferences _prefs;

  @override
  ThemeMode load() =>
      ThemeMode.values.asNameMap()[_prefs.getString(_key)] ?? ThemeMode.system;

  @override
  Future<void> save(ThemeMode mode) async => _prefs.setString(_key, mode.name);
}

class InMemoryThemeModeStore implements ThemeModeStore {
  ThemeMode _mode = ThemeMode.system;

  @override
  ThemeMode load() => _mode;

  @override
  Future<void> save(ThemeMode mode) async => _mode = mode;
}
