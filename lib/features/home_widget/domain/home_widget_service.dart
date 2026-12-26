/// What was tapped on a widget.
class WidgetAction {
  const WidgetAction(this.eventId, {required this.complete});

  final String eventId;

  /// The Done button, rather than just opening the task.
  final bool complete;
}

/// The widgets on the phone's home screen.
abstract interface class HomeWidgetService {
  Future<void> update(String payload);

  /// Removes all event details from the home screen.
  Future<void> clear();

  /// The tap that opened the app, handed out once.
  Future<WidgetAction?> takeAction();

  /// Fires when a widget is tapped while the app is already running.
  Stream<void> get actionArrived;
}

class NoopHomeWidgetService implements HomeWidgetService {
  const NoopHomeWidgetService();

  @override
  Future<void> update(String payload) async {}

  @override
  Future<void> clear() async {}

  @override
  Future<WidgetAction?> takeAction() async => null;

  @override
  Stream<void> get actionArrived => const Stream.empty();
}
