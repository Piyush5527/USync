import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:usync/app/providers.dart';
import 'package:usync/core/time/calendar_date.dart';
import 'package:usync/features/events/data/event_local_data_source.dart';
import 'package:usync/features/events/data/event_mapper.dart';
import 'package:usync/features/events/domain/event.dart';
import 'package:usync/features/home_widget/domain/home_widget_service.dart';
import 'package:usync/features/home_widget/domain/widget_payload.dart';
import 'package:usync/features/reminders/domain/reminder_planner.dart';
import 'package:usync/features/reminders/domain/reminder_scheduler.dart';

import '../helpers/fakes.dart';
import '../helpers/test_app.dart';

const uid = 'demo-user';
final zones = testZones();
// 6 December 2026 in India.
const today = CalendarDate(2026, 12, 6);

class _Widgets extends NoopHomeWidgetService {
  _Widgets({this.tap, List<WidgetTick> ticks = const []}) : ticks = [...ticks];

  WidgetAction? tap;
  final List<WidgetTick> ticks;
  final dropped = <String>[];

  @override
  Future<WidgetAction?> takeAction() async {
    final next = tap;
    tap = null;
    return next;
  }

  @override
  Future<List<WidgetTick>> pendingTicks() async => [...ticks];

  @override
  Future<void> dropTicks(List<String> ids) async {
    dropped.addAll(ids);
    ticks.removeWhere((t) => ids.contains(t.id));
  }
}

Event item(
  String id, {
  EventWhen when = const UndatedWhen(),
  RecurrenceRule? recurrence,
  DateTime? completedAt,
}) =>
    Event(
      id: id,
      title: id,
      description: '',
      category: EventCategory.event,
      priority: EventPriority.normal,
      when: when,
      recurrence: recurrence,
      scope: EventScope.personal,
      createdBy: uid,
      createdAt: testNow,
      updatedAt: testNow,
      completedAt: completedAt,
    );

List<Map<String, dynamic>> todos(List<Event> events) =>
    ((jsonDecode(buildWidgetPayload(events, today, zones))
            as Map<String, dynamic>)['todos'] as List)
        .cast<Map<String, dynamic>>();

Future<InMemoryEventLocalDataSource> source(List<Event> events) async {
  final source = InMemoryEventLocalDataSource();
  await source.writeAll(uid, [for (final e in events) EventMapper.toJson(e)]);
  return source;
}

void main() {
  test('the to-do widget gets undated to-dos and tasks still to do', () {
    final list = todos([
      item('todo'),
      item('overdue', when: const AllDayWhen(CalendarDate(2026, 12, 1))),
      item('today', when: const AllDayWhen(today)),
      item('far', when: const AllDayWhen(CalendarDate(2027, 6, 1))),
      item('finished', completedAt: testNow),
      item('gcal_past', when: const AllDayWhen(CalendarDate(2026, 12, 1))),
      makeEvent(id: 'birthday', category: EventCategory.occasion),
    ]);

    // Dated ones first, oldest at the top.
    expect([for (final t in list) t['id']], ['overdue', 'today', 'todo']);
    expect(list.last['date'], isNull);
    expect(list.last['key'], isNull);
  });

  test('each repeat carries its date and the reminder to stop', () {
    final daily = item(
      'medicine',
      when: TimedWhen(
        startUtc: DateTime.utc(2026, 12, 1, 2, 30),
        timeZone: 'Asia/Kolkata',
      ),
      recurrence: const RecurrenceRule(RecurrenceFrequency.daily),
    );
    final list = todos([daily]);
    final planned = planReminders([daily], testNow, zones);

    expect(list.first['date'], '2026-12-06');
    expect(list.first['series'], isTrue);
    expect(list, hasLength(31));
    // Tomorrow's key is the one the phone has scheduled.
    expect(list[1]['key'], planned.first.key);
  });

  test('a monthly task is there however long the app stays closed', () {
    final rent = item(
      'rent',
      when: const AllDayWhen(CalendarDate(2026, 11, 1)),
      recurrence: const RecurrenceRule(RecurrenceFrequency.monthly),
    );

    expect(todos([rent]).first['date'], '2027-01-01');
  });

  testWidgets('Done on the next-task widget marks the day it showed',
      (tester) async {
    useTallScreen(tester);
    final data = await source([
      item(
        'medicine',
        when: const AllDayWhen(CalendarDate(2026, 12, 1)),
        recurrence: const RecurrenceRule(RecurrenceFrequency.daily),
      ),
    ]);
    await tester.pumpWidget(buildTestApp(
      source: data,
      overrides: [
        homeWidgetServiceProvider.overrideWithValue(_Widgets(
          tap: const WidgetAction('medicine',
              complete: true, date: CalendarDate(2026, 12, 7)),
        )),
      ],
    ));
    await signIn(tester);

    final saved = EventMapper.fromJson((await data.readAll(uid)).single);
    expect(saved.doneThrough, const CalendarDate(2026, 12, 7));
  });

  test('repeats done ahead of time are left out of the other widgets', () {
    final daily = item(
      'medicine',
      when: const AllDayWhen(CalendarDate(2026, 12, 1)),
      recurrence: const RecurrenceRule(RecurrenceFrequency.daily),
    ).markDoneThrough(const CalendarDate(2026, 12, 7), testNow);
    final items = (jsonDecode(buildWidgetPayload([daily], today, zones))
        as Map<String, dynamic>)['items'] as List;

    expect((items.first as Map)['date'], '2026-12-08');
  });

  testWidgets('ticks made on the widget are saved and then forgotten',
      (tester) async {
    useTallScreen(tester);
    final data = await source([
      item('bulbs'),
      item(
        'medicine',
        when: const AllDayWhen(CalendarDate(2026, 12, 1)),
        recurrence: const RecurrenceRule(RecurrenceFrequency.daily),
      ),
      item('moved', when: const AllDayWhen(CalendarDate(2026, 12, 13))),
      item(
        'later',
        when: TimedWhen(
          startUtc: DateTime.utc(2026, 12, 6, 11, 30),
          timeZone: 'Asia/Kolkata',
        ),
      ),
      item('once', when: const AllDayWhen(CalendarDate(2026, 12, 13))),
    ]);
    final widgets = _Widgets(ticks: const [
      WidgetTick('bulbs', eventId: 'bulbs', key: 'bulbs@1'),
      WidgetTick(
        'medicine|2026-12-05',
        eventId: 'medicine',
        date: CalendarDate(2026, 12, 5),
        series: true,
      ),
      WidgetTick('gone', eventId: 'gone'),
      // Same day, another time since.
      WidgetTick(
        'later',
        eventId: 'later',
        date: CalendarDate(2026, 12, 6),
        minutes: 9 * 60,
      ),
      // Ticked for one day, moved to another since.
      WidgetTick('moved', eventId: 'moved', date: CalendarDate(2026, 12, 6)),
      // A repeat ticked before the series was made a one-off.
      WidgetTick(
        'once|2026-12-06',
        eventId: 'once',
        date: CalendarDate(2026, 12, 6),
        series: true,
      ),
    ]);
    // What the widget tick leaves behind to stop the reminder.
    final stopped = InMemoryAcknowledgementStore();
    await stopped.add('bulbs@1');
    await tester.pumpWidget(buildTestApp(
      source: data,
      overrides: [
        homeWidgetServiceProvider.overrideWithValue(widgets),
        acknowledgementStoreProvider.overrideWithValue(stopped),
      ],
    ));
    await signIn(tester);

    // Forgotten once saved, so that undoing brings the reminder back.
    expect(await stopped.load(), isEmpty);
    final saved = {
      for (final json in await data.readAll(uid))
        json['id'] as String: EventMapper.fromJson(json),
    };
    expect(saved['bulbs']!.isDone, isTrue);
    // The day that was ticked, not the day the app was opened.
    expect(saved['medicine']!.doneThrough, const CalendarDate(2026, 12, 5));
    expect(saved['medicine']!.isDone, isFalse);
    expect(saved['moved']!.isDone, isFalse);
    expect(saved['later']!.isDone, isFalse);
    expect(saved['once']!.isDone, isFalse);
    expect(widgets.dropped, [
      'bulbs',
      'medicine|2026-12-05',
      'gone',
      'later',
      'moved',
      'once|2026-12-06',
    ]);
  });

  testWidgets('the + on the widget opens a new to-do', (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(buildTestApp(
      overrides: [
        homeWidgetServiceProvider
            .overrideWithValue(_Widgets(tap: const WidgetAction.newTodo())),
      ],
    ));
    await signIn(tester);

    expect(find.text('New to-do'), findsWidgets);
    expect(find.text('Notify me'), findsOneWidget);
  });

  testWidgets('sheets stay above the navigation bar', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(bottom: 48);
    tester.view.viewPadding = const FakeViewPadding(bottom: 48);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(buildTestApp());
    await signIn(tester);

    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    final add = find.widgetWithText(ListTile, 'Add description');
    expect(tester.getRect(add).bottom, lessThanOrEqualTo(800 - 48));
    // The two rows share one left edge.
    expect(tester.getTopLeft(find.text('Add description')).dx,
        tester.getTopLeft(find.text('Notify me')).dx);

    await tester.tap(find.text('Notify me'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('More options'), 200,
        scrollable: find.byType(Scrollable).last);
    await tester.tap(find.text('More options'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.text('All day').last).bottom,
        lessThanOrEqualTo(800 - 48));
  });
}
