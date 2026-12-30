import '../../../core/time/calendar_date.dart';

/// What was tapped on a widget.
class WidgetAction {
  const WidgetAction(this.eventId, {required this.complete, this.date});

  /// The + button.
  const WidgetAction.newTodo()
      : eventId = null,
        complete = false,
        date = null;

  /// Null to add a new item.
  final String? eventId;

  /// The day the widget showed for it.
  final CalendarDate? date;

  /// The Done button, rather than just opening the task.
  final bool complete;
}

/// Ticked on the to-do widget while the app was not involved.
class WidgetTick {
  const WidgetTick(
    this.id, {
    required this.eventId,
    this.date,
    this.minutes,
    this.series = false,
    this.key,
  });

  final String id;
  final String eventId;

  /// The day the row showed; null for a to-do.
  final CalendarDate? date;

  /// The minute of the day the row showed, if it was timed.
  final int? minutes;

  /// Only this repeat was ticked.
  final bool series;

  /// The reminder the tick stopped.
  final String? key;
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

  Future<List<WidgetTick>> pendingTicks();

  /// Forgets ticks that have been saved, and takes their rows off.
  Future<void> dropTicks(List<String> ids);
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

  @override
  Future<List<WidgetTick>> pendingTicks() async => const [];

  @override
  Future<void> dropTicks(List<String> ids) async {}
}
