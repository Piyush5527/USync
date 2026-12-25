/// The widget on the phone's home screen.
abstract interface class HomeWidgetService {
  Future<void> update(String payload);

  /// Removes all event details from the home screen.
  Future<void> clear();
}

class NoopHomeWidgetService implements HomeWidgetService {
  const NoopHomeWidgetService();

  @override
  Future<void> update(String payload) async {}

  @override
  Future<void> clear() async {}
}
