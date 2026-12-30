import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:usync/app/providers.dart';
import 'package:usync/features/events/data/event_local_data_source.dart';
import 'package:usync/features/events/data/event_mapper.dart';
import 'package:usync/features/events/data/firestore_event_codec.dart';
import 'package:usync/features/events/domain/event.dart';
import 'package:usync/features/home_widget/domain/home_widget_service.dart';
import 'package:usync/features/home_widget/domain/widget_payload.dart';
import 'package:usync/features/reminders/domain/reminder.dart';
import 'package:usync/features/reminders/domain/reminder_planner.dart';
import 'package:usync/features/reminders/domain/reminder_scheduler.dart';

import '../../helpers/fakes.dart';
import '../../helpers/test_app.dart';

class _Scheduler extends NoopReminderScheduler {
  var scheduled = <Reminder>[];
  final cancelled = <String>[];

  @override
  Future<void> replaceAll(List<Reminder> reminders) async =>
      scheduled = reminders;

  @override
  Future<void> cancel(String key) async => cancelled.add(key);
}

class _Widgets extends NoopHomeWidgetService {
  _Widgets([this.tap]);

  WidgetAction? tap;
  final arrived = StreamController<void>.broadcast();
  String payload = '';

  @override
  Future<void> update(String payload) async => this.payload = payload;

  @override
  Future<WidgetAction?> takeAction() async {
    final next = tap;
    tap = null;
    return next;
  }

  @override
  Stream<void> get actionArrived => arrived.stream;
}

Event _task({DateTime? completedAt}) => Event(
      id: 't1',
      title: 'Pay rent',
      description: '',
      category: EventCategory.event,
      priority: EventPriority.high,
      when: TimedWhen(
        startUtc: testNow.toUtc().add(const Duration(hours: 2)),
        timeZone: 'Asia/Kolkata',
      ),
      recurrence: null,
      scope: EventScope.personal,
      createdBy: 'demo-user',
      createdAt: testNow.toUtc(),
      updatedAt: testNow.toUtc(),
      completedAt: completedAt,
    );

Future<InMemoryEventLocalDataSource> _source() async {
  final source = InMemoryEventLocalDataSource();
  await source.writeAll('demo-user', [EventMapper.toJson(_task())]);
  return source;
}

void main() {
  test('a done task is not reminded and not on the widget', () {
    final zones = testZones();
    final done = _task(completedAt: testNow.toUtc());
    final today = zones.toWallTime(testNow, zones.deviceZoneId).date;

    expect(planReminders([_task()], testNow, zones), isNotEmpty);
    expect(planReminders([done], testNow, zones), isEmpty);
    expect(buildWidgetPayload([done], today, zones), '{"items":[],"todos":[]}');
  });

  test('the done time is only stored once there is one', () {
    expect(FirestoreEventCodec.encode(_task()).keys,
        isNot(contains('completedAt')));

    final done = _task(completedAt: testNow.toUtc());
    final read = FirestoreEventCodec.decode(FirestoreEventCodec.encode(done));
    expect(read.completedAt, testNow.toUtc());
  });

  testWidgets('mark a task done early, then undo it', (tester) async {
    useTallScreen(tester);
    final scheduler = _Scheduler();
    await tester.pumpWidget(buildTestApp(
      source: await _source(),
      overrides: [reminderSchedulerProvider.overrideWithValue(scheduler)],
    ));
    await signIn(tester);
    await tester.tap(find.text('Events & Tasks'));
    await tester.pumpAndSettle();
    expect(scheduler.scheduled, isNotEmpty);

    await tester.tap(find.byTooltip('Mark done'));
    await tester.pumpAndSettle();
    expect(find.text('Done'), findsOneWidget);
    expect(scheduler.scheduled, isEmpty);
    expect(scheduler.cancelled, hasLength(1));

    await tester.tap(find.byTooltip('Mark as not done'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Mark done'), findsOneWidget);
    expect(scheduler.scheduled, isNotEmpty);
    await tester.pumpAndSettle(const Duration(seconds: 3));
  });

  testWidgets('Done on the widget completes the task and shows it',
      (tester) async {
    useTallScreen(tester);
    final widgets = _Widgets(const WidgetAction('t1', complete: true));
    await tester.pumpWidget(buildTestApp(
      source: await _source(),
      overrides: [homeWidgetServiceProvider.overrideWithValue(widgets)],
    ));
    await signIn(tester);

    expect(find.text('Mark as not done'), findsOneWidget);
    expect(widgets.payload, '{"items":[],"todos":[]}');
  });

  testWidgets('tapping the widget while open shows the task', (tester) async {
    useTallScreen(tester);
    final widgets = _Widgets();
    await tester.pumpWidget(buildTestApp(
      source: await _source(),
      overrides: [homeWidgetServiceProvider.overrideWithValue(widgets)],
    ));
    await signIn(tester);

    widgets.tap = const WidgetAction('t1', complete: false);
    widgets.arrived.add(null);
    await tester.pumpAndSettle();

    expect(find.text('Mark done'), findsOneWidget);
    expect(find.text('Pay rent'), findsOneWidget);
  });
}
