import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/router.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../events/domain/event.dart';
import '../../events/presentation/events_providers.dart';
import '../domain/reminder.dart';
import '../domain/reminder_planner.dart';
import '../domain/reminder_scheduler.dart';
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
  StreamSubscription<ReminderTap>? _taps;
  Future<void> _queue = Future.value();
  List<Event>? _events;
  bool _syncQueued = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final scheduler = ref.read(reminderSchedulerProvider);
    _taps = scheduler.taps.listen(_open);
    scheduler.launchTap().then((tap) {
      if (tap != null) _open(tap);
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
    // Does nothing once the phone is registered for push.
    final uid = ref.read(authStateProvider).valueOrNull?.uid;
    if (uid != null) unawaited(_registerForPush(uid));
    _sync();
  }

  Future<void> _open(ReminderTap tap) async {
    // Navigating before sign-in is restored would be redirected away.
    final user = await ref.read(authStateProvider.future);
    if (!mounted || user == null) return;
    final router = ref.read(routerProvider);
    final closed = ref.read(maintenanceProvider).isOn;
    if (tap.roomId != null) {
      if (closed) return;
      router.push('/rooms/${tap.roomId}');
      return;
    }
    // An alarm that has stopped ringing opens the event instead.
    final ringing = tap.isAlarm &&
        ref.read(clockProvider).now().difference(startOfKey(tap.key)) <
            alarmRingsFor;
    if (ringing) {
      router.push('/alarm/${Uri.encodeComponent(tap.key)}');
    } else if (!closed) {
      router.push('/events/${eventIdOfKey(tap.key)}');
      if (tap.isAlarm) await ref.read(reminderSchedulerProvider).endAlarm();
    }
  }

  Future<void> _registerForPush(String uid) async {
    try {
      await ref.read(pushServiceProvider).register(uid);
    } on Object catch (e) {
      ref.read(loggerProvider).error('push.register_failed', e);
    }
  }

  /// Many quick changes, such as a calendar sync, are scheduled once.
  void _sync() {
    if (_syncQueued) return;
    _syncQueued = true;
    _enqueue(() async {
      _syncQueued = false;
      final events = _events;
      if (events == null) return;
      final acknowledged = await ref.read(acknowledgementStoreProvider).load();
      await ref.read(reminderSchedulerProvider).replaceAll(planReminders(
            events,
            ref.read(clockProvider).now(),
            ref.read(timeZoneServiceProvider),
            acknowledged: acknowledged,
            fullScreenAlarms: ref.read(fullScreenAlarmsProvider),
          ));
    });
  }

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
      if (auth.isLoading) return;
      final user = auth.valueOrNull;
      if (user != null) {
        // Not queued: a slow network must not delay event reminders.
        unawaited(_registerForPush(user.uid));
        return;
      }
      _events = null;
      _enqueue(ref.read(reminderSchedulerProvider).cancelAll);
    });
    ref.listen(fullScreenAlarmsProvider, (_, __) => _sync());
    ref.listen(eventsProvider, (_, value) {
      if (value.isLoading || !value.hasValue) return;
      _events = value.requireValue;
      _sync();
    });
    return widget.child;
  }
}
