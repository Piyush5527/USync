import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/providers.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/time/calendar_date.dart';
import '../../../../core/time/time_zone_service.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../domain/event.dart';
import '../../domain/next_occurrence.dart';
import '../event_accent.dart';
import '../event_labels.dart';
import '../events_providers.dart';

/// Date block, title and one line of details.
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
    final past = occurrence == null;
    final accent = past
        ? theme.colorScheme.onSurfaceVariant
        : accentFor(context, priority);

    final (date, startUtc) = _resolveStart(zones);
    var time = 'All day';
    if (startUtc != null) {
      final wall = zones.toWallTime(startUtc, zones.deviceZoneId);
      time = formatTime(context, wall.hour, wall.minute);
    }
    final days = today.daysUntil(date);
    final muted = theme.textTheme.bodySmall
        ?.copyWith(color: theme.colorScheme.onSurfaceVariant);

    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.sm + 4),
      child: Row(
        children: [
          _DateBlock(date: date, accent: accent),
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
                Wrap(
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.xs,
                  children: [
                    if (event.category == EventCategory.event)
                      Text(time, style: muted),
                    // "Today" and "Tomorrow" are the section titles.
                    if (days >= 2 && days <= 30)
                      Text('In $days days', style: muted),
                    if (event.isRecurring) Text('Every year', style: muted),
                    if (priority != null && priority != EventPriority.normal)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(priority.icon, size: 14, color: accent),
                          const SizedBox(width: AppSpacing.xs),
                          Text(priority.label,
                              style: muted?.copyWith(
                                  color: accent, fontWeight: FontWeight.w600)),
                        ],
                      ),
                  ],
                ),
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

class _DateBlock extends StatelessWidget {
  const _DateBlock({required this.date, required this.accent});

  final CalendarDate date;
  final Color accent;

  static const _months = [
    'JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', //
    'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC',
  ];

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      label: formatDate(context, date, full: true),
      excludeSemantics: true,
      child: Container(
        width: 54,
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text('${date.day}',
                style: text.titleLarge
                    ?.copyWith(color: accent, fontWeight: FontWeight.bold)),
            Text(_months[date.month - 1],
                style: text.labelSmall?.copyWith(color: accent)),
          ],
        ),
      ),
    );
  }
}
