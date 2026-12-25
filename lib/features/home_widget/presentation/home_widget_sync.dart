import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The day or the time zone may have changed.
    if (state == AppLifecycleState.resumed) _update();
  }

  void _update() {
    final events = _events;
    if (events == null) return;
    final zones = ref.read(timeZoneServiceProvider);
    final today =
        zones.toWallTime(ref.read(clockProvider).now(), zones.deviceZoneId);
    _enqueue(() => ref
        .read(homeWidgetServiceProvider)
        .update(buildWidgetPayload(events, today.date, zones)));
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
    });
    return widget.child;
  }
}
