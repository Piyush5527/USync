import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_skin.dart';

/// The chosen theme and light or dark mode, kept on this phone.
abstract interface class ThemeModeStore {
  ThemeMode load();

  Future<void> save(ThemeMode mode);

  AppSkin loadSkin();

  Future<void> saveSkin(AppSkin skin);
}

class PrefsThemeModeStore implements ThemeModeStore {
  const PrefsThemeModeStore(this._prefs);

  static const _key = 'theme.mode';
  static const _skinKey = 'theme.skin';

  final SharedPreferences _prefs;

  @override
  ThemeMode load() =>
      ThemeMode.values.asNameMap()[_prefs.getString(_key)] ?? ThemeMode.system;

  @override
  Future<void> save(ThemeMode mode) async => _prefs.setString(_key, mode.name);

  @override
  AppSkin loadSkin() =>
      AppSkin.values.asNameMap()[_prefs.getString(_skinKey)] ?? AppSkin.classic;

  @override
  Future<void> saveSkin(AppSkin skin) async =>
      _prefs.setString(_skinKey, skin.name);
}

class InMemoryThemeModeStore implements ThemeModeStore {
  ThemeMode _mode = ThemeMode.system;

  @override
  ThemeMode load() => _mode;

  @override
  Future<void> save(ThemeMode mode) async => _mode = mode;

  AppSkin _skin = AppSkin.classic;

  @override
  AppSkin loadSkin() => _skin;

  @override
  Future<void> saveSkin(AppSkin skin) async => _skin = skin;
}
