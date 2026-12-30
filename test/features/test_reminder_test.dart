import 'package:flutter_test/flutter_test.dart';
import 'package:usync/app/providers.dart';
import 'package:usync/features/reminders/domain/reminder_scheduler.dart';

import '../helpers/test_app.dart';

class _Scheduler extends NoopReminderScheduler {
  _Scheduler({required this.allowed, this.off = const []});

  final bool allowed;
  final List<String> off;
  var tests = 0;

  @override
  Future<ReminderPermissions> permissions() async =>
      ReminderPermissions(notifications: allowed, exactAlarms: true);

  @override
  Future<List<String>> sendTest() async {
    tests++;
    return off;
  }
}

void main() {
  Future<void> send(WidgetTester tester, _Scheduler scheduler) async {
    useTallScreen(tester);
    await tester.pumpWidget(buildTestApp(
      overrides: [reminderSchedulerProvider.overrideWithValue(scheduler)],
    ));
    await signIn(tester);
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reminders'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Send a test reminder'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send a test reminder'));
    await tester.pump();
  }

  testWidgets('a test reminder is sent and said to be sent', (tester) async {
    final scheduler = _Scheduler(allowed: true);
    await send(tester, scheduler);

    expect(scheduler.tests, 1);
    expect(find.textContaining('second one arrives'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets('a category switched off is named', (tester) async {
    await send(tester, _Scheduler(allowed: true, off: ['Reminders']));

    expect(
        find.text('Turned off in phone settings: Reminders.'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets('with notifications off it says so instead', (tester) async {
    final scheduler = _Scheduler(allowed: false);
    await send(tester, scheduler);

    expect(scheduler.tests, 0);
    expect(find.textContaining('Notifications are off'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });
}
