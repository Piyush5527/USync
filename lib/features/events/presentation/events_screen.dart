import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/time/calendar_date.dart';
import '../../../shared/widgets/widgets.dart';
import '../domain/event.dart';
import '../domain/event_schedule.dart';
import 'event_form_screen.dart';
import 'events_providers.dart';
import 'widgets/event_card.dart';

class EventsScreen extends StatelessWidget {
  const EventsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Events'),
          bottom: const TabBar(
            tabs: [Tab(text: 'Occasions'), Tab(text: 'Events & Tasks')],
          ),
        ),
        body: const TabBarView(children: [_OccasionsTab(), _TasksTab()]),
        floatingActionButton: Builder(
          builder: (context) => FloatingActionButton.extended(
            onPressed: () {
              final category = DefaultTabController.of(context).index == 0
                  ? EventCategory.occasion
                  : EventCategory.event;
              showEventFormDialog(context, category: category);
            },
            icon: const Icon(Icons.add),
            label: const Text('Add'),
          ),
        ),
      ),
    );
  }
}

const _listPadding = EdgeInsets.fromLTRB(
  AppSpacing.md,
  AppSpacing.md,
  AppSpacing.md,
  96,
);

void _openDetails(BuildContext context, Event event) =>
    context.push('/events/${event.id}');

class _OccasionsTab extends ConsumerWidget {
  const _OccasionsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncValueView<List<ScheduledEvent>>(
      value: ref.watch(occasionsProvider),
      onRetry: () => ref.invalidate(eventsProvider),
      data: (items) {
        if (items.isEmpty) {
          return EmptyState(
            icon: Icons.cake_outlined,
            title: 'No occasions yet',
            message:
                'Add birthdays, anniversaries and other dates that repeat every year.',
            actionLabel: 'Add occasion',
            onAction: () =>
                showEventFormDialog(context, category: EventCategory.occasion),
          );
        }
        return ListView(
          padding: _listPadding,
          children: _sections(context, items, ref.watch(todayProvider)),
        );
      },
    );
  }
}

/// Soonest first, under "Today", "Tomorrow", "This week" and "Later".
List<Widget> _sections(
  BuildContext context,
  List<ScheduledEvent> items,
  CalendarDate today,
) {
  final widgets = <Widget>[];
  String? current;
  for (final item in items) {
    final title = switch (today.daysUntil(item.occurrence.date)) {
      0 => 'Today',
      1 => 'Tomorrow',
      <= 7 => 'This week',
      _ => 'Later',
    };
    if (title != current) {
      current = title;
      widgets.addAll([
        SectionHeader(title),
        const SizedBox(height: AppSpacing.sm),
      ]);
    }
    widgets.addAll([
      EventCard(
        event: item.event,
        occurrence: item.occurrence,
        onTap: () => _openDetails(context, item.event),
      ),
      const SizedBox(height: AppSpacing.sm),
    ]);
  }
  return widgets;
}

class _TasksTab extends ConsumerWidget {
  const _TasksTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    return AsyncValueView<TaskSchedule>(
      value: ref.watch(taskScheduleProvider),
      onRetry: () => ref.invalidate(eventsProvider),
      data: (schedule) {
        if (schedule.isEmpty) {
          return EmptyState(
            icon: Icons.event_available_outlined,
            title: 'Nothing scheduled',
            message: 'Add an event or task with a date, a time and a priority.',
            actionLabel: 'Add event',
            onAction: () =>
                showEventFormDialog(context, category: EventCategory.event),
          );
        }
        return ListView(
          padding: _listPadding,
          children: [
            ..._sections(
              context,
              [for (final group in schedule.upcoming) ...group.items],
              today,
            ),
            if (schedule.past.isNotEmpty) ...[
              const SectionHeader('Past'),
              const SizedBox(height: AppSpacing.sm),
              for (final event in schedule.past) ...[
                EventCard(
                  event: event,
                  onTap: () => _openDetails(context, event),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
            ],
          ],
        );
      },
    );
  }
}
