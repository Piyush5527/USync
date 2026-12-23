import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../shared/widgets/widgets.dart';
import '../../events/presentation/events_providers.dart';
import '../domain/reminder.dart';

/// Full-screen Very High alert. No snooze; closes itself when ringing ends.
class AlarmScreen extends ConsumerStatefulWidget {
  const AlarmScreen({super.key, required this.reminderKey});

  final String reminderKey;

  @override
  ConsumerState<AlarmScreen> createState() => _AlarmScreenState();
}

class _AlarmScreenState extends ConsumerState<AlarmScreen> {
  Timer? _timeout;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    final left = startOfKey(widget.reminderKey)
        .add(alarmRingsFor)
        .difference(ref.read(clockProvider).now());
    _timeout = Timer(left.isNegative ? Duration.zero : left, _close);
  }

  @override
  void dispose() {
    _timeout?.cancel();
    super.dispose();
  }

  Future<void> _dismiss() async {
    await ref.read(acknowledgementStoreProvider).add(widget.reminderKey);
    await ref.read(reminderSchedulerProvider).cancel(widget.reminderKey);
    await _close();
  }

  Future<void> _close() async {
    if (_closed || !mounted) return;
    _closed = true;
    // First, so other screens are never shown over a locked phone.
    await ref.read(reminderSchedulerProvider).endAlarm();
    if (!mounted) return;
    context.canPop() ? context.pop() : context.go('/events');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final event = ref
        .watch(eventByIdProvider(eventIdOfKey(widget.reminderKey)))
        .valueOrNull;

    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(Icons.alarm, size: 96, color: theme.colorScheme.primary),
                Text(
                  event?.title ?? 'Reminder',
                  style: theme.textTheme.headlineMedium,
                  textAlign: TextAlign.center,
                ),
                Center(
                  child: HoldButton(
                    label: 'Hold to\ndismiss',
                    onConfirmed: _dismiss,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
