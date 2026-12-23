import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:usync/app/app.dart';
import 'package:usync/app/providers.dart';
import 'package:usync/core/time/calendar_date.dart';
import 'package:usync/features/events/domain/event.dart';
import 'package:usync/features/reminders/domain/reminder.dart';
import 'package:usync/features/reminders/domain/reminder_planner.dart';
import 'package:usync/features/reminders/domain/reminder_scheduler.dart';

import '../helpers/fakes.dart';
import '../helpers/test_app.dart';

class _RecordingScheduler extends NoopReminderScheduler {
  List<Reminder>? scheduled;
  bool cancelledAll = false;

  @override
  Future<void> cancelAll() async => cancelledAll = true;

  @override
  Future<void> replaceAll(List<Reminder> reminders) async =>
      scheduled = reminders;
}

void main() {
  final zones = testZones();

  Event timed(Duration fromNow, [EventPriority? priority]) => makeEvent(
        priority: priority,
        when: TimedWhen(
          startUtc: testNow.add(fromNow),
          timeZone: 'Asia/Kolkata',
        ),
      );

  List<int> minutesFromNow(List<Reminder> reminders) =>
      [for (final r in reminders) r.fireAt.difference(testNow).inMinutes];

  test('normal priority reminds once, at the start time', () {
    final plan =
        planReminders([timed(const Duration(hours: 1))], testNow, zones);
    expect(minutesFromNow(plan), [60]);
  });

  test('high priority repeats every 2 minutes within 10 minutes', () {
    final plan = planReminders(
        [timed(const Duration(hours: 1), EventPriority.high)], testNow, zones);
    expect(minutesFromNow(plan), [60, 62, 64, 66, 68]);
    expect({for (final r in plan) r.id}.length, 5);
  });

  test('remaining repeats survive after the event has started', () {
    final plan = planReminders(
        [timed(const Duration(minutes: -3), EventPriority.high)],
        testNow,
        zones);
    expect(minutesFromNow(plan), [1, 3, 5]);
  });

  test('nothing after the window, or once marked Done', () {
    expect(
      planReminders([timed(const Duration(minutes: -11), EventPriority.high)],
          testNow, zones),
      isEmpty,
    );
    final event = timed(const Duration(hours: 1), EventPriority.high);
    final key = planReminders([event], testNow, zones).first.key;
    expect(
      planReminders([event], testNow, zones, acknowledged: {key}),
      isEmpty,
    );
  });

  test('all-day events remind at 9 AM device time', () {
    final plan = planReminders(
      [makeEvent(when: const AllDayWhen(CalendarDate(2026, 12, 20)))],
      testNow,
      zones,
    );
    // 09:00 in Asia/Kolkata.
    expect(plan.single.fireAt, DateTime.utc(2026, 12, 20, 3, 30));
  });

  test('deleted events are not scheduled', () {
    expect(
      planReminders([makeEvent(deletedAt: testNow)], testNow, zones),
      isEmpty,
    );
  });

  testWidgets('added events are scheduled, and cancelled on sign out',
      (tester) async {
    final scheduler = _RecordingScheduler();
    await tester.pumpWidget(buildTestApp(
      overrides: [reminderSchedulerProvider.overrideWithValue(scheduler)],
    ));
    await signIn(tester);
    final container =
        ProviderScope.containerOf(tester.element(find.byType(UsyncApp)));
    final auth = container.read(authRepositoryProvider);
    final uid = auth.currentUser!.uid;

    await container.read(eventRepositoryProvider).save(
          uid,
          makeEvent(uid: uid, priority: EventPriority.high),
        );
    await tester.pumpAndSettle();
    expect(scheduler.scheduled, hasLength(5));

    await auth.signOut();
    await tester.pumpAndSettle();
    expect(scheduler.cancelledAll, isTrue);
  });
}
