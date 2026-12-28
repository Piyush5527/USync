import '../../../core/time/clock.dart';
import '../../events/domain/event.dart';
import '../domain/calendar_api.dart';

/// A pretend Google Calendar for demo mode and tests.
class InMemoryCalendar implements CalendarAuth, CalendarApi {
  InMemoryCalendar({Clock clock = const SystemClock()}) : _clock = clock;

  static const account = 'demo@example.com';

  final Clock _clock;
  final entries = <String, RemoteEvent>{};
  var list = const [
    GoogleCalendar(id: account, name: 'Demo calendar', isPrimary: true),
  ];

  /// Set to make the next calls fail.
  CalendarFailure? failure;

  @override
  Future<CalendarApi> open({
    String? accountEmail,
    required bool interactive,
  }) async {
    _check();
    return this;
  }

  @override
  Future<void> disconnect(String accountEmail) async {}

  @override
  Future<List<GoogleCalendar>> calendars() async {
    _check();
    return list;
  }

  /// Yearly series come back as one occurrence, as Google expands them.
  @override
  Future<List<RemoteEvent>> events(
      String calendarId, DateTime from, DateTime to) async {
    _check();
    return [
      for (final e in entries.values)
        if (e.rrule != null && !e.cancelled)
          RemoteEvent(
            id: '${e.id}_${from.year}',
            title: e.title,
            description: e.description,
            when: e.when,
            seriesId: e.id,
            usyncId: e.usyncId,
            updated: e.updated,
          )
        else if (_inside(e.when, from, to))
          e,
    ];
  }

  @override
  Future<RemoteEvent?> get(String calendarId, String eventId) async {
    _check();
    return entries[eventId];
  }

  @override
  Future<void> insert(
    String calendarId, {
    required String id,
    required String usyncId,
    required String title,
    required String description,
    required EventWhen when,
    String? rrule,
  }) async {
    _check();
    if (entries.containsKey(id)) throw const CalendarFailure('Duplicate id.');
    put(RemoteEvent(
      id: id,
      usyncId: usyncId,
      title: title,
      description: description,
      when: when,
      rrule: rrule,
      updated: _clock.now().toUtc(),
    ));
  }

  @override
  Future<void> update(
    String calendarId,
    RemoteEvent current, {
    String? title,
    String? description,
    EventWhen? when,
    String? rrule,
  }) async {
    _check();
    put(RemoteEvent(
      id: current.id,
      usyncId: current.usyncId,
      title: title ?? current.title,
      description: description ?? current.description,
      when: when ?? current.when,
      rrule: rrule == null ? current.rrule : (rrule.isEmpty ? null : rrule),
      updated: _clock.now().toUtc(),
    ));
  }

  @override
  Future<void> delete(String calendarId, String eventId) async {
    _check();
    cancel(eventId);
  }

  void put(RemoteEvent event) => entries[event.id] = event;

  /// Like Google, a deleted event stays, marked cancelled.
  void cancel(String id) => entries[id] = RemoteEvent(id: id, cancelled: true);

  void _check() {
    final error = failure;
    if (error != null) throw error;
  }

  bool _inside(EventWhen? when, DateTime from, DateTime to) {
    final start = switch (when) {
      TimedWhen(:final startUtc) => startUtc,
      AllDayWhen(:final date) => DateTime.utc(date.year, date.month, date.day),
      UndatedWhen() || null => null,
    };
    return start == null || (!start.isBefore(from) && start.isBefore(to));
  }
}
