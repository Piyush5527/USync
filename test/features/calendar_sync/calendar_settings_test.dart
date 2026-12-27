import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:usync/app/providers.dart';
import 'package:usync/features/calendar_sync/data/in_memory_calendar.dart';
import 'package:usync/features/calendar_sync/domain/calendar_api.dart';
import 'package:usync/features/events/domain/event.dart';

import '../../helpers/fakes.dart';
import '../../helpers/test_app.dart';

Future<void> _connect(WidgetTester tester, InMemoryCalendar google) async {
  useTallScreen(tester);
  await tester.pumpWidget(buildTestApp(
    overrides: [calendarAuthProvider.overrideWithValue(google)],
  ));
  await signIn(tester);
  await tester.tap(find.text('Settings'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Google Calendar'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Connect Google Calendar'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Demo calendar'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Events'));
  await tester.pumpAndSettle();
}

Future<void> _createOccasion(WidgetTester tester, String title) async {
  await tester.tap(find.text('Occasions'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Create'));
  await tester.pumpAndSettle();
  await tester.enterText(find.widgetWithText(TextField, 'Title'), title);
  await tester.tap(find.byType(FilledButton).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a new event reaches the calendar by itself', (tester) async {
    final google = InMemoryCalendar(clock: FixedClock(testNow));
    await _connect(tester, google);

    await _createOccasion(tester, 'Mom birthday');

    expect(google.entries.values.map((e) => e.title), ['Mom birthday']);
  });

  testWidgets('the sync button brings in changes and reports problems',
      (tester) async {
    final google = InMemoryCalendar(clock: FixedClock(testNow));
    await _connect(tester, google);
    google.put(RemoteEvent(
      id: 'abcde1',
      title: 'Dentist',
      when: TimedWhen(
        startUtc: testNow.toUtc().add(const Duration(days: 1)),
        timeZone: 'UTC',
      ),
      updated: testNow.toUtc(),
    ));

    await tester.tap(find.byTooltip('Sync with Google Calendar'));
    await tester.pumpAndSettle();
    expect(find.text('Calendar synced'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 3));
    await tester.tap(find.text('Events & Tasks'));
    await tester.pumpAndSettle();
    expect(find.text('Dentist'), findsOneWidget);

    google.failure = const CalendarOfflineFailure('No connection.');
    await tester.tap(find.byTooltip('Sync with Google Calendar'));
    await tester.pumpAndSettle();
    expect(find.text('No connection.'), findsOneWidget);
    expect(find.byIcon(Icons.sync_problem), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 3));
  });

  testWidgets('connect a calendar, see it synced, then disconnect',
      (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(buildTestApp());
    await signIn(tester);
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Google Calendar'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Connect Google Calendar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Demo calendar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Last synced'), findsOneWidget);

    await tester.tap(find.text('Disconnect'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Disconnect'));
    await tester.pumpAndSettle();
    expect(find.text('Connect Google Calendar'), findsOneWidget);
  });
}
