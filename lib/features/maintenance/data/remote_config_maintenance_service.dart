import 'dart:async';

import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/widgets.dart';

import '../../../core/logging/app_logger.dart';
import '../domain/maintenance_service.dart';

/// Reads the switch from Firebase Remote Config, which costs no database
/// reads. The database is taken offline while it is on.
class RemoteConfigMaintenanceService implements MaintenanceService {
  RemoteConfigMaintenanceService(
    this._config,
    this._setDatabaseOnline,
    this._logger,
  );

  static const modeKey = 'maintenance_mode';
  static const messageKey = 'maintenance_message';

  final FirebaseRemoteConfig _config;
  final Future<void> Function(bool online) _setDatabaseOnline;
  final AppLogger _logger;
  final _changes = StreamController<MaintenanceStatus>.broadcast();
  var _current = const MaintenanceStatus();

  @override
  MaintenanceStatus get current => _current;

  @override
  Stream<MaintenanceStatus> get changes => _changes.stream;

  /// Call before anything reads the database.
  Future<void> start() async {
    await _guard(() async {
      await _config.ensureInitialized();
      await _config.setDefaults(const {modeKey: false, messageKey: ''});
      // The value seen last time applies at once, even offline.
      await _apply();
      // Flipping the switch reaches open apps within seconds.
      _config.onConfigUpdated.listen(
        (_) => _guard(() async {
          await _config.activate();
          await _apply();
        }),
        onError: (Object e) =>
            _logger.info('maintenance.listen_failed:${e.runtimeType}'),
      );
      AppLifecycleListener(onResume: refresh);
    });
    // A slow network must not hold up the app.
    await refresh().timeout(const Duration(seconds: 3), onTimeout: () {});
  }

  @override
  Future<void> refresh() => _guard(() async {
        await _config.setConfigSettings(RemoteConfigSettings(
          fetchTimeout: const Duration(seconds: 10),
          // While it is on, look every time so that "off" is seen at once.
          minimumFetchInterval:
              _current.isOn ? Duration.zero : const Duration(minutes: 15),
        ));
        await _config.fetchAndActivate();
        await _apply();
      });

  Future<void> _apply() async {
    final status = MaintenanceStatus(
      isOn: _config.getBool(modeKey),
      message: _config.getString(messageKey).trim(),
    );
    if (status == _current) return;
    if (status.isOn != _current.isOn) {
      await _guard(() => _setDatabaseOnline(!status.isOn));
    }
    _changes.add(_current = status);
  }

  /// The switch failing must never stop the app working.
  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } on Object catch (e) {
      _logger.info('maintenance.failed:${e.runtimeType}');
    }
  }
}
