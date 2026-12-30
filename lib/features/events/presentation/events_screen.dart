import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/time/calendar_date.dart';
import '../../../shared/widgets/widgets.dart';
import '../../calendar_sync/presentation/calendar_sync_button.dart';
import '../domain/event.dart';
import '../domain/event_schedule.dart';
import 'calendar_tab.dart';
import 'event_sheet.dart';
import 'events_providers.dart';
import 'widgets/event_card.dart';

class EventsScreen extends ConsumerWidget {
  const EventsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Events'),
          actions: const [CalendarSyncButton()],
          bottom: const TabBar(
            tabs: [
              _FittedTab('Calendar'),
              _FittedTab('Occasions'),
              _FittedTab('Events & Tasks'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [CalendarTab(), _OccasionsTab(), _TasksTab()],
        ),
        floatingActionButton: Builder(
          builder: (context) => FloatingActionButton.extended(
            onPressed: () {
              final tab = DefaultTabController.of(context).index;
              showEventSheet(
                context,
                category: tab == 1 ? EventCategory.occasion : null,
                // From the calendar, start on the chosen day.
                date: tab == 0 ? ref.read(selectedDayProvider) : null,
              );
            },
            icon: const Icon(Icons.add),
            label: const Text('Create'),
          ),
        ),
      ),
    );
  }
}

/// Shrinks its label instead of cutting it off at large font sizes.
class _FittedTab extends StatelessWidget {
  const _FittedTab(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Tab(
        child: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
      );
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
            actionLabel: 'Create occasion',
            onAction: () =>
                showEventSheet(context, category: EventCategory.occasion),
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

/// Soonest first, under "This week" and then by month.
List<Widget> _sections(
  BuildContext context,
  List<ScheduledEvent> items,
  CalendarDate today,
) {
  final groups = <String, List<ScheduledEvent>>{};
  for (final item in items) {
    final date = item.occurrence.date;
    final month = DateTime(date.year, date.month);
    final title = today.daysUntil(date) <= 7
        ? 'This week'
        : date.year == today.year
            ? _monthNames[date.month - 1]
            : MaterialLocalizations.of(context).formatMonthYear(month);
    (groups[title] ??= []).add(item);
  }
  return [
    for (final group in groups.entries) ...[
      SectionHeader(group.key),
      const SizedBox(height: AppSpacing.sm),
      ListGroup(
        indent: 76,
        children: [
          for (final item in group.value)
            EventCard(
              event: item.event,
              occurrence: item.occurrence,
              onTap: () => _openDetails(context, item.event),
            ),
        ],
      ),
      const SizedBox(height: AppSpacing.lg),
    ],
  ];
}

const _monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June', //
  'July', 'August', 'September', 'October', 'November', 'December',
];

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
            message: 'Add a to-do, and turn on "Notify me" to be reminded.',
            actionLabel: 'Create to-do',
            onAction: () => showEventSheet(context),
          );
        }
        return ListView(
          padding: _listPadding,
          children: [
            ..._flatList(context, 'To-dos', schedule.todos),
            ..._sections(
              context,
              [for (final group in schedule.upcoming) ...group.items],
              today,
            ),
            ..._flatList(context, 'Past', schedule.past),
            ..._flatList(context, 'Done', schedule.done),
          ],
        );
      },
    );
  }
}

List<Widget> _flatList(
        BuildContext context, String title, List<Event> events) =>
    [
      if (events.isNotEmpty) ...[
        SectionHeader(title),
        const SizedBox(height: AppSpacing.sm),
        ListGroup(
          indent: 76,
          children: [
            for (final event in events)
              EventCard(
                event: event,
                onTap: () => _openDetails(context, event),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
      ],
    ];
