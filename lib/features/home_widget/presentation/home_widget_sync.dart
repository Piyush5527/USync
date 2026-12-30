import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/router.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../events/domain/event.dart';
import '../../events/presentation/event_sheet.dart';
import '../../events/presentation/events_providers.dart';
import '../domain/widget_payload.dart';

/// Keeps the home-screen widget in step with the signed-in user's events.
class HomeWidgetSync extends ConsumerStatefulWidget {
  const HomeWidgetSync({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<HomeWidgetSync> createState() => _HomeWidgetSyncState();
}

class _HomeWidgetSyncState extends ConsumerState<HomeWidgetSync>
    with WidgetsBindingObserver {
  Future<void> _queue = Future.value();
  List<Event>? _events;
  bool _updateQueued = false;
  bool _applying = false;
  bool _creating = false;
  StreamSubscription<void>? _actions;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _actions = ref
        .read(homeWidgetServiceProvider)
        .actionArrived
        .listen((_) => _handleTap());
  }

  @override
  void dispose() {
    _actions?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // The day or the time zone may have changed, or a to-do been ticked.
    _update();
    _applyTicks();
  }

  /// Completes or opens the task that was tapped on a widget. Waits until the
  /// events are loaded; until then the tap stays on the Android side.
  Future<void> _handleTap() async {
    if (_events == null) return;
    try {
      final action = await ref.read(homeWidgetServiceProvider).takeAction();
      if (action == null || !mounted) return;
      if (action.eventId == null) {
        await _create();
        return;
      }
      final event = _events?.where((e) => e.id == action.eventId).firstOrNull;
      if (event == null) return;
      if (action.complete && !event.isDone) {
        final completion = ref.read(taskCompletionProvider);
        final date = action.date;
        if (date != null && event.isSeries) {
          await completion.completeRepeat(event, date);
        } else {
          await completion.setDone(event, true);
        }
      }
      if (mounted) ref.read(routerProvider).push('/events/${event.id}');
    } on Object catch (e) {
      ref.read(loggerProvider).error('widget.tap_failed', e);
    }
  }

  /// The + on the to-do widget.
  Future<void> _create() async {
    // This widget sits above the navigator, so it borrows its context.
    final navigator =
        ref.read(routerProvider).routerDelegate.navigatorKey.currentContext;
    if (navigator == null || _creating || ref.read(maintenanceProvider).isOn) {
      return;
    }
    _creating = true;
    try {
      await showEventSheet(navigator);
    } finally {
      _creating = false;
    }
  }

  /// Saves what was ticked on the to-do widget while the app was away.
  Future<void> _applyTicks() async {
    final uid = ref.read(currentUserProvider)?.uid;
    if (uid == null || _events == null || _applying) return;
    if (ref.read(maintenanceProvider).isOn) return;
    _applying = true;
    try {
      final widgets = ref.read(homeWidgetServiceProvider);
      final ticks = await widgets.pendingTicks();
      if (ticks.isEmpty || !mounted) return;
      // Read afresh: a list still in the cache could undo a change made on
      // another phone. Offline this throws, and the ticks are kept.
      final events = {
        for (final e in await ref.read(eventRepositoryProvider).allEvents(uid))
          e.id: e,
      };
      final completion = ref.read(taskCompletionProvider);
      final saved = <String>[];
      for (final tick in ticks) {
        final event = events[tick.eventId];
        // Dropped if the task was since removed, finished or rescheduled.
        if (event != null &&
            !event.isDeleted &&
            !event.isDone &&
            event.category == EventCategory.event &&
            event.isSeries == tick.series) {
          if (tick.series) {
            await completion.completeRepeat(event, tick.date!);
          } else if (taskTime(event, ref.read(timeZoneServiceProvider)) ==
              (tick.date, tick.minutes)) {
            await completion.setDone(event, true);
          }
        }
        saved.add(tick.id);
        // Saved now, so the account says it is done. Forgetting the stopped
        // reminder lets it come back if the task is marked not done.
        if (tick.key != null) {
          await ref.read(acknowledgementStoreProvider).remove(tick.key!);
        }
      }
      await widgets.dropTicks(saved);
    } on Object catch (e) {
      // Tried again the next time the app is opened.
      ref.read(loggerProvider).error('widget.tick_failed', e);
    } finally {
      _applying = false;
    }
  }

  /// Many quick changes, such as a calendar sync, redraw the widget once.
  void _update() {
    if (_updateQueued) return;
    _updateQueued = true;
    _enqueue(() async {
      _updateQueued = false;
      final events = _events;
      if (events == null) return;
      final zones = ref.read(timeZoneServiceProvider);
      final today =
          zones.toWallTime(ref.read(clockProvider).now(), zones.deviceZoneId);
      await ref
          .read(homeWidgetServiceProvider)
          .update(buildWidgetPayload(events, today.date, zones));
    });
  }

  /// One change at a time, so a sign-out cannot be overtaken by an update.
  void _enqueue(Future<void> Function() task) {
    _queue = _queue.then((_) async {
      if (!mounted) return;
      try {
        await task();
      } on Object catch (e) {
        ref.read(loggerProvider).error('widget.update_failed', e);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authStateProvider, (_, auth) {
      if (auth.isLoading || auth.valueOrNull != null) return;
      _events = null;
      _enqueue(ref.read(homeWidgetServiceProvider).clear);
    });
    ref.listen(eventsProvider, (_, value) {
      if (value.isLoading || !value.hasValue) return;
      _events = value.requireValue;
      _update();
      _applyTicks();
      _handleTap();
    });
    return widget.child;
  }
}
