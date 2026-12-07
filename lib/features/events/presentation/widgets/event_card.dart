import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/providers.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/time/calendar_date.dart';
import '../../../../core/time/time_zone_service.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../domain/event.dart';
import '../../domain/next_occurrence.dart';
import '../event_labels.dart';
import '../events_providers.dart';
import 'priority_badge.dart';

class EventCard extends ConsumerWidget {
  const EventCard(
      {super.key, required this.event, this.occurrence, this.onTap});

  final Event event;

  /// Null for events that are over; the card then shows the original date.
  final Occurrence? occurrence;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final zones = ref.watch(timeZoneServiceProvider);
    final today = ref.watch(todayProvider);
    final theme = Theme.of(context);
    final priority = event.priority;

    final (date, startUtc) = _resolveStart(zones);
    var time = 'All day';
    if (startUtc != null) {
      final wall = zones.toWallTime(startUtc, zones.deviceZoneId);
      time = formatTime(context, wall.hour, wall.minute);
    }

    final subtitle = event.category == EventCategory.occasion
        ? '${relativeDay(context, date, today)} · ${formatDate(context, date)}'
        : '${formatDate(context, date)} · $time';

    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          Icon(
            event.category == EventCategory.occasion
                ? Icons.cake_outlined
                : Icons.event_outlined,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(event.title,
                    style: theme.textTheme.titleMedium,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
                const SizedBox(height: AppSpacing.xs),
                Text(subtitle, style: theme.textTheme.bodyMedium),
                if (priority != null || event.isRecurring) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    children: [
                      if (priority != null) PriorityBadge(priority),
                      if (event.isRecurring)
                        const AppBadge(label: 'Every year', icon: Icons.repeat),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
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
