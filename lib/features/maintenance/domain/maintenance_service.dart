import 'package:flutter/foundation.dart';

/// The owner's kill switch: while it is on, the app leaves the backend alone.
@immutable
class MaintenanceStatus {
  const MaintenanceStatus({this.isOn = false, this.message = ''});

  final bool isOn;

  /// What the owner wants to tell people; may be empty.
  final String message;

  @override
  bool operator ==(Object other) =>
      other is MaintenanceStatus &&
      other.isOn == isOn &&
      other.message == message;

  @override
  int get hashCode => Object.hash(isOn, message);
}

abstract interface class MaintenanceService {
  MaintenanceStatus get current;

  Stream<MaintenanceStatus> get changes;

  /// Asks for the latest value now.
  Future<void> refresh();
}
