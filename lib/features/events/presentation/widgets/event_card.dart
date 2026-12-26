import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/providers.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/time/calendar_date.dart';
import '../../../../core/time/time_zone_service.dart';
import '../../domain/event.dart';
import '../../domain/next_occurrence.dart';
import '../event_labels.dart';
import '../toggle_done.dart';
import 'priority_badge.dart';

/// One event or occasion, led by its date tile. Place it in a `ListGroup`.
class EventCard extends ConsumerWidget {
  const EventCard(
      {super.key, required this.event, this.occurrence, this.onTap});

  final Event event;

  /// Null for events that are over; the row then shows the original date.
  final Occurrence? occurrence;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final zones = ref.watch(timeZoneServiceProvider);
    final theme = Theme.of(context);
    final priority = event.priority;
    final muted = theme.colorScheme.onSurfaceVariant;
    final occasion = event.category == EventCategory.occasion;
    final done = event.isDone;

    final (date, startUtc) = _resolveStart(zones);
    var time = 'All day';
    if (startUtc != null) {
      final wall = zones.toWallTime(startUtc, zones.deviceZoneId);
      time = formatTime(context, wall.hour, wall.minute);
    }

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md, vertical: AppSpacing.sm + 4),
        child: Row(
          children: [
            _DateTile(date: date),
            const SizedBox(width: AppSpacing.sm + 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.title,
                    style: done
                        ? theme.textTheme.bodyLarge?.copyWith(
                            color: muted,
                            decoration: TextDecoration.lineThrough)
                        : theme.textTheme.bodyLarge,
                  ),
                  Text(
                    occasion ? 'Occasion, ${time.toLowerCase()}' : time,
                    style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            // High and very high show the priority mark.
            if (priority != null && priority != EventPriority.normal && !done)
              PriorityBadge(priority),
            if (occasion)
              Icon(Icons.cake_rounded, color: muted)
            else
              IconButton(
                tooltip: done ? 'Mark as not done' : 'Mark done',
                icon: Icon(
                  done ? Icons.check_circle : Icons.radio_button_unchecked,
                  color: done ? theme.colorScheme.primary : muted,
                ),
                onPressed: () => toggleDone(context, ref, event),
              ),
          ],
        ),
      ),
    );
  }

  (CalendarDate, DateTime?) _resolveStart(TimeZoneService zones) {
    final next = occurrence;
    if (next != null) return (next.date, next.startUtc);
    return switch (event.when) {
      AllDayWhen(:final date) => (date, null),
      TimedWhen(:final startUtc) => (
          zones.toWallTime(startUtc, zones.deviceZoneId).date,
          startUtc
        ),
    };
  }
}

class _DateTile extends StatelessWidget {
  const _DateTile({required this.date});

  final CalendarDate date;

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onPrimaryContainer;
    return Semantics(
      label: formatDate(context, date, full: true),
      excludeSemantics: true,
      child: Container(
        constraints: const BoxConstraints(minWidth: 48, minHeight: 52),
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        decoration: BoxDecoration(
          color: theme.colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('${date.day}'.padLeft(2, '0'),
                style: theme.textTheme.titleLarge?.copyWith(color: color)),
            Text(_months[date.month - 1],
                style: theme.textTheme.labelSmall?.copyWith(color: color)),
          ],
        ),
      ),
    );
  }
}
