import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/errors/failure.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/calendar_api.dart';
import '../domain/calendar_sync_store.dart';

/// How soon opening the app syncs again.
const autoSyncInterval = Duration(minutes: 5);

@immutable
class CalendarSyncState {
  const CalendarSyncState({
    this.connection,
    this.busy = false,
    this.problem,
    this.needsReconnect = false,
  });

  /// Null while not connected.
  final CalendarConnection? connection;
  final bool busy;
  final String? problem;
  final bool needsReconnect;
}

/// The calendars of the account the user just allowed.
typedef CalendarChoices = ({List<GoogleCalendar> calendars, String account});

final calendarSyncProvider =
    NotifierProvider<CalendarSyncController, CalendarSyncState>(
        CalendarSyncController.new);

class CalendarSyncController extends Notifier<CalendarSyncState> {
  DateTime? _lastAttempt;
  String? _uid;

  /// A change arrived while a sync was running.
  bool _again = false;

  CalendarSyncStore get _store => ref.read(calendarSyncStoreProvider);

  @override
  CalendarSyncState build() {
    _uid = ref.watch(currentUserProvider.select((user) => user?.uid));
    _lastAttempt = null;
    _again = false;
    final uid = _uid;
    return CalendarSyncState(
        connection: uid == null ? null : _store.connection(uid));
  }

  /// Asks for access and lists the calendars; null if that did not work.
  Future<CalendarChoices?> askForCalendars() async {
    final before = state.connection;
    state = CalendarSyncState(connection: before, busy: true);
    try {
      final api = await ref
          .read(calendarAuthProvider)
          .open(accountEmail: before?.accountEmail, interactive: true);
      final calendars = await api.calendars();
      state = CalendarSyncState(connection: before);
      if (calendars.isEmpty) return null;
      final primary = calendars.firstWhere((c) => c.isPrimary,
          orElse: () => calendars.first);
      return (calendars: calendars, account: primary.id);
    } on Object catch (e) {
      _fail(before, e);
      return null;
    }
  }

  Future<void> useCalendar(GoogleCalendar calendar, String account) async {
    final uid = _uid;
    if (uid == null) return;
    // Links belong to the calendar they were made in.
    if (state.connection?.calendarId != calendar.id) {
      await _store.saveLinks(uid, const {});
    }
    final connection = CalendarConnection(
      calendarId: calendar.id,
      calendarName: calendar.name,
      accountEmail: account,
    );
    await _store.saveConnection(uid, connection);
    state = CalendarSyncState(connection: connection);
    await sync();
  }

  /// Asks for access again after it was lost, then syncs.
  Future<void> reconnect() => sync(interactive: true);

  Future<void> syncIfStale() async {
    final last = _lastAttempt;
    if (last != null &&
        ref.read(clockProvider).now().difference(last) < autoSyncInterval) {
      return;
    }
    await sync();
  }

  /// Returns what went wrong, or null. While a sync is already running, asks
  /// it to run once more instead.
  Future<String?> sync({bool interactive = false}) async {
    final uid = _uid;
    final connection = state.connection;
    if (uid == null || connection == null) return null;
    if (ref.read(maintenanceProvider).isOn) return null;
    if (state.busy) {
      _again = true;
      return null;
    }
    _again = false;
    _lastAttempt = ref.read(clockProvider).now();
    state = CalendarSyncState(connection: connection, busy: true);
    try {
      final api = await ref.read(calendarAuthProvider).open(
          accountEmail: connection.accountEmail, interactive: interactive);
      final failed = await ref
          .read(calendarSyncEngineProvider)
          .sync(uid, api, connection.calendarId);
      final synced = connection.syncedAt(ref.read(clockProvider).now());
      await _store.saveConnection(uid, synced);
      if (_uid != uid) return null;
      state = CalendarSyncState(
        connection: synced,
        problem: failed == 0
            ? null
            : '$failed ${failed == 1 ? 'event' : 'events'} could not be '
                'synced and will be tried again.',
      );
    } on Object catch (e) {
      if (_uid != uid) return null;
      // So that the next time the app is opened tries again.
      _lastAttempt = null;
      _fail(connection, e);
      return state.problem;
    }
    if (_again && _uid == uid) return sync();
    return state.problem;
  }

  /// Stops syncing. Nothing is deleted on either side.
  Future<void> disconnect() async {
    final uid = _uid;
    final connection = state.connection;
    if (uid == null || connection == null || state.busy) return;
    state = CalendarSyncState(connection: connection, busy: true);
    try {
      await ref.read(calendarAuthProvider).disconnect(connection.accountEmail);
    } on Object catch (e) {
      // Already revoked, or offline: forget the calendar either way.
      ref.read(loggerProvider).info('calendar.revoke_failed:${e.runtimeType}');
    }
    await _store.clear(uid);
    state = const CalendarSyncState();
  }

  void _fail(CalendarConnection? connection, Object error) {
    ref.read(loggerProvider).info('calendar.sync_failed:${error.runtimeType}');
    state = CalendarSyncState(
      connection: connection,
      problem: failureMessage(error),
      needsReconnect: error is CalendarAuthFailure,
    );
  }
}
