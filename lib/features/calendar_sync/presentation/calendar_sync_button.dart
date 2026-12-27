import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/widgets/widgets.dart';
import 'calendar_sync_providers.dart';

/// Syncs on demand; shown while a calendar is connected.
class CalendarSyncButton extends ConsumerWidget {
  const CalendarSyncButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(calendarSyncProvider);
    if (state.connection == null) return const SizedBox.shrink();
    if (state.busy) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: SizedBox.square(
          dimension: 24,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            semanticsLabel: 'Syncing calendar',
          ),
        ),
      );
    }
    return IconButton(
      icon: Icon(state.problem == null ? Icons.sync : Icons.sync_problem),
      tooltip: 'Sync with Google Calendar',
      onPressed: () async {
        final toast = AppToast.of(context);
        final problem = await ref
            .read(calendarSyncProvider.notifier)
            .sync(interactive: true);
        toast.show(problem ?? 'Calendar synced');
      },
    );
  }
}
