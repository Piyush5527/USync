import 'dart:async';

import '../domain/maintenance_service.dart';

/// Demo mode and tests: off unless a test turns it on.
class InMemoryMaintenanceService implements MaintenanceService {
  final _changes = StreamController<MaintenanceStatus>.broadcast();
  var _current = const MaintenanceStatus();

  @override
  MaintenanceStatus get current => _current;

  @override
  Stream<MaintenanceStatus> get changes => _changes.stream;

  @override
  Future<void> refresh() async {}

  void set(MaintenanceStatus status) => _changes.add(_current = status);
}
