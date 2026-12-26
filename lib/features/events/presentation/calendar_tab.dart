import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/time/calendar_date.dart';
import '../../../shared/widgets/widgets.dart';
import '../domain/calendar_entries.dart';
import '../domain/event.dart';
import 'event_labels.dart';
import 'events_providers.dart';
import 'widgets/event_card.dart';

/// Month view; the chosen day's events are listed underneath.
class CalendarTab extends ConsumerWidget {
  const CalendarTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final selected = ref.watch(selectedDayProvider) ?? today;
    final zones = ref.watch(timeZoneServiceProvider);
    final theme = Theme.of(context);
    final priorities = theme.extension<PriorityColors>()!;

    return AsyncValueView<List<Event>>(
      value: ref.watch(eventsProvider),
      onRetry: () => ref.invalidate(eventsProvider),
      data: (events) {
        final month = entriesBetween(
          events,
          CalendarDate(selected.year, selected.month, 1),
          CalendarDate(selected.year, selected.month,
              CalendarDate.daysInMonth(selected.year, selected.month)),
          zones,
        );
        // Occasions have no priority and use the main colour.
        Color colorOf(int level) =>
            level == 0 ? theme.colorScheme.primary : priorities.of(level);
        final markers = {
          for (final day in month.entries)
            day.key: ([
              for (final e in day.value)
                if (!e.event.isDone) (e.event.priority?.index ?? -1) + 1,
            ]..sort((a, b) => b.compareTo(a)))
                .map(colorOf)
                .toList(),
        };
        final entries = month[selected] ?? const [];

        return ListView(
          padding: const EdgeInsets.fromLTRB(
              AppSpacing.md, AppSpacing.md, AppSpacing.md, 96),
          children: [
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: MonthCalendar(
                selected: selected,
                today: today,
                markers: markers,
                onSelected: (date) =>
                    ref.read(selectedDayProvider.notifier).state = date,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            SectionHeader(formatDate(context, selected, full: true)),
            const SizedBox(height: AppSpacing.sm),
            if (entries.isEmpty)
              const InfoBanner(
                icon: Icons.event_available_outlined,
                message: 'Nothing on this day.',
              )
            else
              ListGroup(
                indent: 76,
                children: [
                  for (final entry in entries)
                    EventCard(
                      event: entry.event,
                      occurrence: entry.occurrence,
                      onTap: () => context.push('/events/${entry.event.id}'),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }
}
