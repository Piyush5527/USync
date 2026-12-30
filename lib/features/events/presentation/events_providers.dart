import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/errors/failure.dart';
import '../../../core/time/calendar_date.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../calendar_sync/presentation/calendar_sync_providers.dart';
import '../../reminders/domain/reminder_planner.dart';
import '../domain/event.dart';
import '../domain/event_schedule.dart';
import '../domain/next_occurrence.dart';

final eventsProvider = StreamProvider.autoDispose<List<Event>>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return const Stream.empty();
  return ref.watch(eventRepositoryProvider).watchEvents(user.uid);
});

/// Today's date on the device calendar.
final todayProvider = Provider.autoDispose<CalendarDate>((ref) {
  final zones = ref.watch(timeZoneServiceProvider);
  return zones
      .toWallTime(ref.watch(clockProvider).now(), zones.deviceZoneId)
      .date;
});

/// The day chosen on the calendar; null means today.
final selectedDayProvider = StateProvider<CalendarDate?>((ref) => null);

final occasionsProvider =
    Provider.autoDispose<AsyncValue<List<ScheduledEvent>>>((ref) {
  final now = ref.watch(clockProvider).now();
  final zones = ref.watch(timeZoneServiceProvider);
  return ref
      .watch(eventsProvider)
      .whenData((events) => scheduleOccasions(events, now, zones));
});

final taskScheduleProvider =
    Provider.autoDispose<AsyncValue<TaskSchedule>>((ref) {
  final now = ref.watch(clockProvider).now();
  final zones = ref.watch(timeZoneServiceProvider);
  return ref
      .watch(eventsProvider)
      .whenData((events) => scheduleTasks(events, now, zones));
});

final eventByIdProvider =
    Provider.autoDispose.family<AsyncValue<Event?>, String>((ref, id) {
  return ref.watch(eventsProvider).whenData(
        (events) => events.where((e) => e.id == id).firstOrNull,
      );
});

final eventEditorProvider =
    AsyncNotifierProvider.autoDispose<EventEditor, void>(EventEditor.new);

/// Runs save/delete and exposes loading and error state to the UI.
class EventEditor extends AutoDisposeAsyncNotifier<void> {
  @override
  Future<void> build() async {}

  /// Returns the saved item, or null if saving failed.
  Future<Event?> save(EventDraft draft, {Event? existing}) async {
    Event? saved;
    final ok = await _run(() async {
      final user = ref.read(currentUserProvider);
      if (user == null) throw const PermissionDeniedFailure();
      saved = await ref
          .read(saveEventUseCaseProvider)
          .call(uid: user.uid, draft: draft, existing: existing);
    });
    return ok ? saved : null;
  }

  Future<bool> delete(String eventId) {
    return _run(() async {
      final user = ref.read(currentUserProvider);
      if (user == null) throw const PermissionDeniedFailure();
      await ref
          .read(deleteEventUseCaseProvider)
          .call(uid: user.uid, eventId: eventId);
    });
  }

  Future<bool> _run(Future<void> Function() action) async {
    final calendar = ref.read(calendarSyncProvider.notifier);
    state = const AsyncLoading();
    state = await AsyncValue.guard(action);
    if (state.hasError) {
      ref.read(loggerProvider).error('events.editor_failed', state.error!);
    } else {
      // Not awaited: saving must not wait for Google.
      unawaited(calendar.sync());
    }
    return !state.hasError;
  }
}

final taskCompletionProvider = Provider<TaskCompletion>(TaskCompletion.new);

/// Marks tasks done from a list, the details screen or the widget.
class TaskCompletion {
  const TaskCompletion(this._ref);

  final Ref _ref;

  /// A repeating task is done one time only; [endSeries] stops it for good.
  /// Returns the date that was marked, if it was a repeat.
  Future<CalendarDate?> setDone(Event event, bool done) async {
    final now = _ref.read(clockProvider).now();
    final zones = _ref.read(timeZoneServiceProvider);
    // An ended series has no repeat to mark; it is restarted instead.
    final oneTime = event.isSeries && !event.isDone;
    final current = oneTime ? currentOccurrence(event, now, zones) : null;
    final occurrence =
        !oneTime ? null : (done ? current?.date : event.doneThrough);
    await _save(event, done, occurrence);
    if (done) await _stopReminding(event, now);
    return occurrence;
  }

  /// Marks the repeat on [date], which may not be the current one any more.
  Future<void> completeRepeat(Event event, CalendarDate date) async {
    final done = event.doneThrough;
    if (done != null && !done.isBefore(date)) return;
    await _save(event, true, date);
    final zones = _ref.read(timeZoneServiceProvider);
    await _stopReminding(
        event, zones.toUtc(WallTime(date, 12, 0), zones.deviceZoneId));
  }

  Future<void> endSeries(Event event) async {
    await _save(event, true, null);
    await _stopReminding(event, _ref.read(clockProvider).now());
  }

  Future<void> _save(Event event, bool done, CalendarDate? occurrence) async {
    final user = _ref.read(currentUserProvider);
    if (user == null) throw const PermissionDeniedFailure();
    final calendar = _ref.read(calendarSyncProvider.notifier);
    await _ref
        .read(setEventDoneUseCaseProvider)
        .call(uid: user.uid, event: event, done: done, occurrence: occurrence);
    // An ended or restarted series changes its copy in Google too.
    if (event.isSeries && occurrence == null) unawaited(calendar.sync());
  }

  /// Also removes a reminder that is showing or ringing right now.
  Future<void> _stopReminding(Event event, DateTime now) async {
    final zones = _ref.read(timeZoneServiceProvider);
    final today = zones.toWallTime(now, zones.deviceZoneId).date;
    final from = event.isRecurring
        ? zones.toUtc(WallTime(today, 0, 0), zones.deviceZoneId)
        : DateTime.utc(1970);
    final start = reminderStart(event, from, zones);
    if (start == null) return;
    try {
      await _ref
          .read(reminderSchedulerProvider)
          .cancel(reminderKey(event.id, start));
    } on Object catch (e) {
      _ref.read(loggerProvider).error('reminders.cancel_failed', e);
    }
  }
}
