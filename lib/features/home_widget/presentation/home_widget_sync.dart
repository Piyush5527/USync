import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/router.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../events/domain/event.dart';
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
    // The day or the time zone may have changed.
    if (state == AppLifecycleState.resumed) _update();
  }

  /// Completes or opens the task that was tapped on a widget. Waits until the
  /// events are loaded; until then the tap stays on the Android side.
  Future<void> _handleTap() async {
    if (_events == null) return;
    try {
      final action = await ref.read(homeWidgetServiceProvider).takeAction();
      if (action == null || !mounted) return;
      final event = _events?.where((e) => e.id == action.eventId).firstOrNull;
      if (event == null) return;
      if (action.complete && !event.isDone) {
        await ref.read(taskCompletionProvider).setDone(event, true);
      }
      if (mounted) ref.read(routerProvider).push('/events/${event.id}');
    } on Object catch (e) {
      ref.read(loggerProvider).error('widget.tap_failed', e);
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
      _handleTap();
    });
    return widget.child;
  }
}
