import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:usync/core/time/calendar_date.dart';
import 'package:usync/features/events/data/event_local_data_source.dart';
import 'package:usync/features/events/data/event_mapper.dart';
import 'package:usync/features/events/data/event_repository_impl.dart';
import 'package:usync/features/events/domain/calendar_entries.dart';
import 'package:usync/features/events/domain/event.dart';
import 'package:usync/features/events/domain/event_use_cases.dart';
import 'package:usync/features/events/domain/event_validator.dart';
import 'package:usync/features/events/domain/next_occurrence.dart';
import 'package:usync/features/reminders/domain/reminder_planner.dart';
import 'package:usync/core/logging/app_logger.dart';

import '../../helpers/fakes.dart';
import '../../helpers/test_app.dart';

final zones = testZones();

/// A task at 8:00 in India, first on [day] of December 2026.
Event repeating(
  RecurrenceFrequency every, {
  int day = 1,
  EventPriority priority = EventPriority.normal,
  CalendarDate? doneThrough,
}) =>
    Event(
      id: 'r1',
      title: 'Medicine',
      description: '',
      category: EventCategory.event,
      priority: priority,
      when: TimedWhen(
        startUtc: DateTime.utc(2026, 12, day, 2, 30),
        timeZone: 'Asia/Kolkata',
      ),
      recurrence: RecurrenceRule(every),
      scope: EventScope.personal,
      createdBy: 'u1',
      createdAt: testNow,
      updatedAt: testNow,
      doneThrough: doneThrough,
    );

List<int> days(Iterable<Occurrence> occurrences, int count) =>
    [for (final o in occurrences.take(count)) o.date.day];

void main() {
  test('daily, weekly and monthly repeats follow on from now', () {
    // Now is 15:30 on 6 December in India.
    expect(
        days(
            upcomingOccurrences(
                repeating(RecurrenceFrequency.daily), testNow, zones),
            3),
        [7, 8, 9]);
    expect(
        days(
            upcomingOccurrences(
                repeating(RecurrenceFrequency.weekly), testNow, zones),
            3),
        [8, 15, 22]);
    expect(
        nextOccurrence(repeating(RecurrenceFrequency.monthly), testNow, zones)!
            .date,
        const CalendarDate(2027, 1, 1));
  });

  test('a month without the day uses its last one', () {
    final dates = repeatDates(const CalendarDate(2026, 12, 31),
            RecurrenceFrequency.monthly, const CalendarDate(2026, 12, 31))
        .take(4)
        .toList();
    expect(dates, const [
      CalendarDate(2026, 12, 31),
      CalendarDate(2027, 1, 31),
      CalendarDate(2027, 2, 28),
      CalendarDate(2027, 3, 31),
    ]);
  });

  test('the calendar shows every repeat in the month', () {
    final month = entriesBetween(
      [repeating(RecurrenceFrequency.weekly)],
      const CalendarDate(2026, 12, 1),
      const CalendarDate(2026, 12, 31),
      zones,
    );
    expect([for (final d in month.keys) d.day]..sort(), [1, 8, 15, 22, 29]);
  });

  test('a repeat marked done is skipped, and only that one', () {
    final event = repeating(RecurrenceFrequency.daily,
        doneThrough: const CalendarDate(2026, 12, 7));
    expect(days(upcomingOccurrences(event, testNow, zones), 2), [8, 9]);
  });

  test('several repeats are queued ahead', () {
    final reminders =
        planReminders([repeating(RecurrenceFrequency.daily)], testNow, zones);
    expect(reminders, hasLength(14));
    expect(reminders.map((r) => r.key).toSet(), hasLength(14));
  });

  test('a repeating task may start today after its time has passed', () {
    final validator = EventValidator(zones, FixedClock(testNow));
    EventDraft draft(int day) => EventDraft(
          title: 'Medicine',
          description: '',
          category: EventCategory.event,
          priority: EventPriority.normal,
          repeat: RecurrenceFrequency.daily,
          when: TimedWhen(
            startUtc: DateTime.utc(2026, 12, day, 2, 30),
            timeZone: 'Asia/Kolkata',
          ),
        );
    expect(validator.validate(draft(6)), isEmpty);
    expect(validator.validate(draft(5)),
        {EventField.when: EventValidationError.inThePast});
  });

  test('removing the date replaces the item', () async {
    final repository = EventRepositoryImpl(
        InMemoryEventLocalDataSource(), const SilentAppLogger());
    final dated = makeEvent();
    await repository.save('u1', dated);
    final save = SaveEventUseCase(
      repository: repository,
      validator: EventValidator(zones, FixedClock(testNow)),
      clock: FixedClock(testNow),
      ids: SequentialIdGenerator(),
    );

    final saved = await save(
      uid: 'u1',
      existing: dated,
      draft: const EventDraft(
        title: 'Title',
        description: '',
        category: EventCategory.event,
        priority: EventPriority.normal,
        when: UndatedWhen(),
      ),
    );

    expect(saved.id, isNot(dated.id));
    final all = await repository.allEvents('u1');
    expect(all.singleWhere((e) => e.id == dated.id).isDeleted, isTrue);
    expect(all.singleWhere((e) => e.id == saved.id).isUndated, isTrue);
  });

  test('a to-do without a date and a done repeat survive saving', () {
    final todo = makeEvent(when: const UndatedWhen());
    final series = repeating(RecurrenceFrequency.monthly,
        doneThrough: const CalendarDate(2026, 12, 7));
    final back = EventMapper.fromJson(EventMapper.toJson(series));

    expect(EventMapper.fromJson(EventMapper.toJson(todo)).isUndated, isTrue);
    expect(back.recurrence, series.recurrence);
    expect(back.doneThrough, series.doneThrough);
  });

  testWidgets('without "Notify me" it is a to-do that can be ticked off',
      (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(buildTestApp());
    await signIn(tester);
    await tester.tap(find.text('Events & Tasks'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    await enterTitle(tester, 'Buy bulbs');
    await saveSheet(tester);

    expect(find.text('To-dos'), findsOneWidget);
    expect(find.text('Buy bulbs'), findsOneWidget);

    await tester.tap(find.byTooltip('Mark done'));
    await tester.pumpAndSettle();
    expect(find.text('To-dos'), findsNothing);
    expect(find.text('Done'), findsWidgets);
  });

  testWidgets('a daily task is done one time, and the series can be ended',
      (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(buildTestApp());
    await signIn(tester);
    await tester.tap(find.text('Events & Tasks'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    await enterTitle(tester, 'Medicine');
    await tester.tap(find.text('Notify me'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Repeat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Every day'));
    await tester.pumpAndSettle();
    await saveSheet(tester);
    await saveSheet(tester);
    expect(find.textContaining('Every day'), findsOneWidget);

    await tester.tap(find.byTooltip('Mark done'));
    await tester.pumpAndSettle();
    // Still listed, on its next day.
    expect(find.text('Medicine'), findsOneWidget);
    expect(find.text('Done'), findsNothing);

    await tester.tap(find.text('Medicine'));
    await tester.pumpAndSettle();
    expect(find.text('Undo last done'), findsOneWidget);
    await tester.tap(find.text('End series'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'End series'));
    await tester.pumpAndSettle();

    expect(find.text('Ended'), findsOneWidget);
    expect(find.text('Restart series'), findsOneWidget);
  });

  testWidgets('the schedule sheet switches between calendar and wheels',
      (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(buildTestApp());
    await signIn(tester);

    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Notify me'));
    await tester.pumpAndSettle();
    expect(find.text('Schedule reminder'), findsOneWidget);

    // The month title opens the date wheels, the time the time wheels.
    await tester.tap(find.text('December 2026').last);
    await tester.pumpAndSettle();
    expect(find.text('Dec'), findsNothing);
    expect(find.text('December'), findsWidgets);
    await tester.tap(find.byType(ChoiceChip).last);
    await tester.pumpAndSettle();
    expect(find.text('00'), findsWidgets);
  });
}
