import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:usync/core/time/calendar_date.dart';
import 'package:usync/features/events/domain/calendar_entries.dart';
import 'package:usync/features/events/domain/event.dart';
import 'package:usync/features/home_widget/domain/widget_payload.dart';
import 'package:usync/features/rooms/domain/invite_code.dart';

import '../helpers/fakes.dart';
import '../helpers/test_app.dart';

Event _event(
  String title,
  EventWhen when, {
  EventPriority? priority,
  bool yearly = false,
}) =>
    Event(
      id: title,
      title: title,
      description: '',
      category: yearly ? EventCategory.occasion : EventCategory.event,
      priority: priority,
      when: when,
      recurrence: yearly ? RecurrenceRule.yearly : null,
      scope: EventScope.personal,
      createdBy: 'demo-user',
      createdAt: testNow,
      updatedAt: testNow,
    );

void main() {
  final zones = testZones();

  test('yearly events appear once a year, from their first year on', () {
    final events = [
      _event('Birthday', const AllDayWhen(CalendarDate(2025, 3, 5)),
          yearly: true),
    ];

    final days = entriesBetween(events, const CalendarDate(2024, 1, 1),
        const CalendarDate(2027, 12, 31), zones);

    expect(days.keys.map((d) => d.year).toList()..sort(), [2025, 2026, 2027]);
  });

  test('widget data carries the priority level of each day', () {
    final today = zones.toWallTime(testNow, zones.deviceZoneId).date;
    final payload = jsonDecode(buildWidgetPayload(
      [
        _event('Rent', AllDayWhen(today), priority: EventPriority.veryHigh),
        _event('Mum', AllDayWhen(today), yearly: true),
      ],
      today,
      zones,
    )) as Map<String, dynamic>;

    final items = payload['items'] as List;
    expect(items.take(2).map((i) => (i['title'], i['level'])),
        [('Mum', 0), ('Rent', 3)]);
  });

  test('a typed code ignores case, spaces and dashes', () {
    expect(normalizeInviteCode(' ab2c-d3ef '), 'AB2CD3EF');
  });

  testWidgets('an event created on the calendar shows under that day',
      (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(buildTestApp());
    await signIn(tester);

    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    await enterTitle(tester, 'Dentist today');
    await tester.tap(find.text('Notify me'));
    await tester.pumpAndSettle();
    // All day, so the date alone decides where it appears.
    await tester.tap(find.text('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    await saveSheet(tester);
    await saveSheet(tester);

    expect(find.text('Dentist today'), findsOneWidget);
    expect(find.text('Nothing on this day.'), findsNothing);
  });

  testWidgets('dark mode can be chosen in Settings', (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(buildTestApp());
    await signIn(tester);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Appearance'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();

    final context = tester.element(find.text('Appearance'));
    expect(Theme.of(context).brightness, Brightness.dark);
  });
}
