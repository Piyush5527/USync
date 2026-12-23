import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/router.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../events/domain/event.dart';
import '../../events/presentation/events_providers.dart';
import '../domain/reminder_planner.dart';
import 'reminder_providers.dart';

/// Keeps scheduled reminders in step with the signed-in user's events.
class ReminderSync extends ConsumerStatefulWidget {
  const ReminderSync({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<ReminderSync> createState() => _ReminderSyncState();
}

class _ReminderSyncState extends ConsumerState<ReminderSync>
    with WidgetsBindingObserver {
  StreamSubscription<String>? _taps;
  Future<void> _queue = Future.value();
  List<Event>? _events;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final scheduler = ref.read(reminderSchedulerProvider);
    _taps = scheduler.openedEvents.listen(_open);
    scheduler.launchEventId().then((id) {
      if (id != null) _open(id);
    });
  }

  @override
  void dispose() {
    _taps?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // Permissions may have changed in system settings.
    ref.invalidate(reminderPermissionsProvider);
    _sync();
  }

  void _open(String eventId) {
    if (mounted) ref.read(routerProvider).push('/events/$eventId');
  }

  void _sync() => _enqueue(() async {
        final events = _events;
        if (events == null) return;
        final acknowledged =
            await ref.read(acknowledgementStoreProvider).load();
        await ref.read(reminderSchedulerProvider).replaceAll(planReminders(
              events,
              ref.read(clockProvider).now(),
              ref.read(timeZoneServiceProvider),
              acknowledged: acknowledged,
            ));
      });

  /// One scheduler change at a time.
  void _enqueue(Future<void> Function() task) {
    _queue = _queue.then((_) async {
      if (!mounted) return;
      try {
        await task();
      } on Object catch (e) {
        ref.read(loggerProvider).error('reminders.sync_failed', e);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authStateProvider, (_, auth) {
      if (auth.isLoading || auth.valueOrNull != null) return;
      _events = null;
      _enqueue(ref.read(reminderSchedulerProvider).cancelAll);
    });
    ref.listen(eventsProvider, (_, value) {
      if (value.isLoading || !value.hasValue) return;
      _events = value.requireValue;
      _sync();
    });
    return widget.child;
  }
}
