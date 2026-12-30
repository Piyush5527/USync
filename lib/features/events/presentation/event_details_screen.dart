import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/failure.dart';
import '../../../shared/widgets/widgets.dart';
import '../../calendar_sync/presentation/calendar_sync_providers.dart';
import '../domain/event.dart';
import '../domain/next_occurrence.dart';
import 'event_sheet.dart';
import 'event_labels.dart';
import 'events_providers.dart';
import 'toggle_done.dart';
import 'widgets/priority_badge.dart';

class EventDetailsScreen extends ConsumerWidget {
  const EventDetailsScreen({super.key, required this.eventId});

  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(eventByIdProvider(eventId));
    final event = value.valueOrNull;

    return Scaffold(
      appBar: AppBar(
        actions: [
          if (event != null) ...[
            IconButton(
              tooltip: 'Edit',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => _edit(context, event),
            ),
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _confirmDelete(context, ref, event),
            ),
          ],
        ],
      ),
      body: SafeArea(
        top: false,
        child: AsyncValueView<Event?>(
          value: value,
          onRetry: () => ref.invalidate(eventsProvider),
          data: (event) => event == null
              ? const EmptyState(
                  icon: Icons.search_off,
                  title: 'Event not found',
                  message: 'It may have been deleted.',
                )
              : _Details(event: event),
        ),
      ),
    );
  }

  Future<void> _edit(BuildContext context, Event event) async {
    final router = GoRouter.of(context);
    final saved = await showEventSheet(context, existing: event);
    // Removing the date replaces the item, so this page is out of date.
    if (saved != null && saved.id != event.id) router.pop();
  }

  Future<void> _confirmDelete(
      BuildContext context, WidgetRef ref, Event event) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete "${event.title}"?',
      message: ref.read(calendarSyncProvider).connection == null
          ? 'This removes it from your events.'
          : 'This removes it from your events and, at the next sync, from '
              'Google Calendar.',
      confirmLabel: 'Delete',
    );
    if (!confirmed || !context.mounted) return;

    final toast = AppToast.of(context);
    final router = GoRouter.of(context);
    final deleted =
        await ref.read(eventEditorProvider.notifier).delete(event.id);
    if (deleted) {
      router.pop();
      toast.show('Event deleted');
    } else {
      final error = ref.read(eventEditorProvider).error;
      toast.show(error == null ? 'Could not delete.' : failureMessage(error));
    }
  }
}

class _Details extends ConsumerWidget {
  const _Details({required this.event});

  final Event event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final zones = ref.watch(timeZoneServiceProvider);
    final priority = event.priority;

    final now = ref.watch(clockProvider).now();
    final series = event.isSeries && !event.isDone;
    final current = series ? currentOccurrence(event, now, zones) : null;
    final doneThrough = event.doneThrough;
    final doneOnce = series &&
        doneThrough != null &&
        !doneThrough.isBefore(zones.toWallTime(now, zones.deviceZoneId).date);

    // Times are shown as this phone reads them.
    final (whenText, zoneText) = switch (event.when) {
      UndatedWhen() => ('No date, so no reminder', null),
      AllDayWhen(:final date) => (
          '${formatDate(context, date, full: true)} · All day',
          null
        ),
      TimedWhen(:final startUtc, :final timeZone) => () {
          final here = zones.toWallTime(startUtc, zones.deviceZoneId);
          final there = zones.toWallTime(startUtc, timeZone);
          return (
            '${formatDate(context, here.date, full: true)} · '
                '${formatTime(context, here.hour, here.minute)}',
            here == there
                ? timeZone
                : '${formatDate(context, there.date)}, '
                    '${formatTime(context, there.hour, there.minute)} '
                    'in ${timeZone.replaceAll('_', ' ')}'
          );
        }(),
    };

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Text(event.title, style: theme.textTheme.headlineSmall),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            AppBadge(label: event.category.label),
            const AppBadge(label: 'Personal', icon: Icons.lock_outline),
            if (event.recurrence case final rule?)
              AppBadge(label: rule.frequency.label, icon: Icons.repeat),
            if (priority != null && !event.isUndated) PriorityBadge(priority),
            if (event.isDone)
              AppBadge(
                  label: event.isSeries ? 'Ended' : 'Done',
                  icon: Icons.check_circle_outline),
            if (event.isFromGoogle)
              const AppBadge(
                  label: 'From Google Calendar', icon: Icons.cloud_outlined),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        if (series) ...[
          if (current != null) ...[
            AppButton(
              label: 'Done this time',
              icon: Icons.check,
              onPressed: () => toggleDone(context, ref, event, done: true),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          if (doneOnce) ...[
            AppButton(
              label: 'Undo last done',
              icon: Icons.undo,
              variant: AppButtonVariant.secondary,
              onPressed: () => toggleDone(context, ref, event, done: false),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          AppButton(
            label: 'End series',
            icon: Icons.event_busy,
            variant: AppButtonVariant.secondary,
            onPressed: () => _confirmEnd(context, ref, event),
          ),
          const SizedBox(height: AppSpacing.md),
        ] else if (event.category == EventCategory.event) ...[
          AppButton(
            label: !event.isDone
                ? 'Mark done'
                : event.isSeries
                    ? 'Restart series'
                    : 'Mark as not done',
            icon: event.isDone ? Icons.undo : Icons.check,
            variant: event.isDone
                ? AppButtonVariant.secondary
                : AppButtonVariant.primary,
            onPressed: () => toggleDone(context, ref, event),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _DetailRow(icon: Icons.event, text: whenText),
              if (current != null)
                _DetailRow(
                    icon: Icons.repeat,
                    text:
                        'Next: ${formatDate(context, current.date, full: true)}'),
              if (zoneText != null)
                _DetailRow(icon: Icons.public, text: zoneText),
              if (priority != null && !event.isUndated)
                _DetailRow(icon: priority.icon, text: priority.behavior),
              if (event.description.isNotEmpty)
                _DetailRow(icon: Icons.notes, text: event.description),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        const InfoBanner(
          icon: Icons.lock_outline,
          message: 'Personal events are visible only to you.',
        ),
      ],
    );
  }
}

Future<void> _confirmEnd(
    BuildContext context, WidgetRef ref, Event event) async {
  final toast = AppToast.of(context);
  final completion = ref.read(taskCompletionProvider);
  final confirmed = await showConfirmDialog(
    context,
    title: 'End "${event.title}"?',
    message: 'It stops repeating and reminding. You can restart it later.',
    confirmLabel: 'End series',
  );
  if (!confirmed) return;
  try {
    await completion.endSeries(event);
    toast.show('Series ended');
  } on Object catch (e) {
    toast.show(failureMessage(e));
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}
