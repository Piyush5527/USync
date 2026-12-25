import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../shared/widgets/widgets.dart';
import '../domain/calendar_api.dart';
import '../domain/calendar_sync_store.dart';
import 'calendar_sync_providers.dart';

class CalendarSettingsSection extends ConsumerWidget {
  const CalendarSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(calendarSyncProvider);
    final controller = ref.read(calendarSyncProvider.notifier);
    final connection = state.connection;
    final problem = state.problem;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (connection == null)
          const Text(
            'Copy your events to a Google calendar and see its events here. '
            'Changes and deletions are copied both ways, from last month to '
            'the next 12 months.',
          )
        else
          ..._status(context, connection, state),
        if (problem != null) ...[
          const SizedBox(height: AppSpacing.sm),
          InfoBanner(icon: Icons.error_outline, message: problem),
        ],
        const SizedBox(height: AppSpacing.md),
        if (connection == null)
          AppButton(
            label: 'Connect Google Calendar',
            icon: Icons.link,
            variant: AppButtonVariant.secondary,
            isLoading: state.busy,
            onPressed: () => _choose(context, ref),
          )
        else ...[
          AppButton(
            label: state.needsReconnect ? 'Reconnect' : 'Sync now',
            icon: Icons.sync,
            variant: AppButtonVariant.secondary,
            isLoading: state.busy,
            onPressed:
                state.needsReconnect ? controller.reconnect : controller.sync,
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton(
                onPressed: state.busy ? null : () => _choose(context, ref),
                child: const Text('Change calendar'),
              ),
              TextButton(
                onPressed: state.busy ? null : () => _disconnect(context, ref),
                child: const Text('Disconnect'),
              ),
            ],
          ),
        ],
      ],
    );
  }

  List<Widget> _status(
    BuildContext context,
    CalendarConnection connection,
    CalendarSyncState state,
  ) {
    final theme = Theme.of(context);
    final l10n = MaterialLocalizations.of(context);
    final last = connection.lastSyncedAt?.toLocal();
    return [
      Text(connection.calendarName, style: theme.textTheme.titleMedium),
      Text(connection.accountEmail, style: theme.textTheme.bodyMedium),
      const SizedBox(height: AppSpacing.sm),
      Text(
        state.busy
            ? 'Syncing…'
            : last == null
                ? 'Not synced yet'
                : 'Last synced ${l10n.formatMediumDate(last)}, '
                    '${l10n.formatTimeOfDay(TimeOfDay.fromDateTime(last))}',
        style: theme.textTheme.bodyMedium,
      ),
    ];
  }

  Future<void> _choose(BuildContext context, WidgetRef ref) async {
    final controller = ref.read(calendarSyncProvider.notifier);
    final choices = await controller.askForCalendars();
    if (choices == null || !context.mounted) return;
    final chosen = await showDialog<GoogleCalendar>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Choose a calendar'),
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Text(
              'Your events will be added to it, and its events will appear '
              'here. Deleting on one side deletes on the other.',
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final calendar in choices.calendars)
            ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              leading: const Icon(Icons.calendar_month),
              title: Text(calendar.name),
              onTap: () => Navigator.of(dialogContext).pop(calendar),
            ),
        ],
      ),
    );
    if (chosen != null) {
      await controller.useCalendar(chosen, choices.account);
    }
  }

  Future<void> _disconnect(BuildContext context, WidgetRef ref) async {
    final controller = ref.read(calendarSyncProvider.notifier);
    final confirmed = await showConfirmDialog(
      context,
      title: 'Disconnect Google Calendar?',
      message: 'Events already copied stay in both places, but are no longer '
          'kept in step.',
      confirmLabel: 'Disconnect',
    );
    if (confirmed) await controller.disconnect();
  }
}
