import 'package:flutter_test/flutter_test.dart';
import 'package:usync/core/logging/app_logger.dart';
import 'package:usync/core/time/calendar_date.dart';
import 'package:usync/features/calendar_sync/data/in_memory_calendar.dart';
import 'package:usync/features/calendar_sync/domain/calendar_api.dart';
import 'package:usync/features/calendar_sync/domain/calendar_sync_engine.dart';
import 'package:usync/features/calendar_sync/domain/calendar_sync_store.dart';
import 'package:usync/features/events/data/event_local_data_source.dart';
import 'package:usync/features/events/data/event_repository_impl.dart';
import 'package:usync/features/events/domain/event.dart';

import '../../helpers/fakes.dart';

const uid = 'demo-user';
const calendarId = InMemoryCalendar.account;

void main() {
  late EventRepositoryImpl events;
  late InMemoryCalendar google;
  late InMemoryCalendarSyncStore store;
  final clock = FixedClock(testNow);
  final later = testNow.toUtc().add(const Duration(hours: 1));
  final soon = testNow.toUtc().add(const Duration(days: 3));

  CalendarSyncEngine engine([CalendarSyncStore? other]) => CalendarSyncEngine(
        events: events,
        store: other ?? store,
        clock: clock,
        zones: testZones(),
        logger: const SilentAppLogger(),
      );

  Future<int> sync() => engine().sync(uid, google, calendarId);

  setUp(() {
    events = EventRepositoryImpl(
        InMemoryEventLocalDataSource(), const SilentAppLogger());
    google = InMemoryCalendar(clock: clock);
    store = InMemoryCalendarSyncStore();
  });

  Event event({
    String id = 'e1',
    String title = 'Dentist',
    DateTime? start,
    EventPriority priority = EventPriority.high,
    DateTime? updatedAt,
  }) =>
      Event(
        id: id,
        title: title,
        description: '',
        category: EventCategory.event,
        priority: priority,
        when: TimedWhen(startUtc: start ?? soon, timeZone: 'Asia/Kolkata'),
        recurrence: null,
        scope: EventScope.personal,
        createdBy: uid,
        createdAt: testNow.toUtc(),
        updatedAt: updatedAt ?? testNow.toUtc(),
      );

  RemoteEvent theirs(
    String id, {
    String title = 'Standup',
    DateTime? updated,
    String? usyncId,
  }) =>
      RemoteEvent(
        id: id,
        title: title,
        when: TimedWhen(startUtc: soon, timeZone: 'Asia/Kolkata'),
        updated: updated ?? testNow.toUtc(),
        usyncId: usyncId,
      );

  Future<List<Event>> live() async => [
        for (final e in await events.allEvents(uid))
          if (!e.isDeleted) e,
      ];

  List<RemoteEvent> onGoogle() =>
      google.entries.values.where((e) => !e.cancelled).toList();

  test('a USync event is copied once, however often it syncs', () async {
    await events.save(uid, event());

    await sync();
    await sync();

    expect(onGoogle().single.title, 'Dentist');
    expect(onGoogle().single.usyncId, 'e1');
    expect(await live(), hasLength(1));
  });

  test('a Google event is copied with normal priority', () async {
    google.put(theirs('g1'));

    await sync();
    await sync();

    final copy = (await live()).single;
    expect(copy.id, 'gcal_g1');
    expect(copy.isFromGoogle, isTrue);
    expect(copy.priority, EventPriority.normal);
    expect(google.entries, hasLength(1));
  });

  test('edits travel both ways and priority stays', () async {
    await events.save(uid, event());
    await sync();

    await events.save(uid, event(title: 'Dentist at 5', updatedAt: later));
    await sync();
    final copy = onGoogle().single;
    expect(copy.title, 'Dentist at 5');

    google.put(theirs(copy.id, title: 'Dentist moved', usyncId: 'e1'));
    await sync();
    final mine = (await live()).single;
    expect(mine.title, 'Dentist moved');
    expect(mine.priority, EventPriority.high);
  });

  test('when both changed, the newer one wins', () async {
    await events.save(uid, event());
    await sync();
    final id = onGoogle().single.id;

    await events.save(uid, event(title: 'Mine', updatedAt: later));
    google.put(theirs(id, title: 'Older', usyncId: 'e1'));
    await sync();

    expect(onGoogle().single.title, 'Mine');
    expect((await live()).single.title, 'Mine');
  });

  test('deleting in USync deletes in Google', () async {
    await events.save(uid, event());
    await sync();

    await events.delete(uid, 'e1', later);
    await sync();

    expect(onGoogle(), isEmpty);
    expect(await live(), isEmpty);
  });

  test('deleting in Google deletes in USync and it stays deleted', () async {
    google.put(theirs('g1'));
    await sync();

    google.cancel('g1');
    await sync();
    await sync();

    expect(await live(), isEmpty);
    expect(onGoogle(), isEmpty);
  });

  test('a second phone makes no copies', () async {
    await events.save(uid, event());
    google.put(theirs('g1'));
    await sync();

    await engine(InMemoryCalendarSyncStore()).sync(uid, google, calendarId);

    expect(await live(), hasLength(2));
    expect(google.entries, hasLength(2));
  });

  test('an occasion becomes one yearly series', () async {
    await events.save(
      uid,
      Event(
        id: 'o1',
        title: 'Anniversary',
        description: '',
        category: EventCategory.occasion,
        priority: null,
        when: const AllDayWhen(CalendarDate(2020, 3, 4)),
        recurrence: RecurrenceRule.yearly,
        scope: EventScope.personal,
        createdBy: uid,
        createdAt: testNow.toUtc(),
        updatedAt: testNow.toUtc(),
      ),
    );

    await sync();
    await sync();

    expect(onGoogle().single.yearly, isTrue);
    expect((await live()).single.id, 'o1');

    google.cancel(onGoogle().single.id);
    await sync();
    expect(await live(), isEmpty);
  });

  test('a repeat is copied, changed and ended', () async {
    Event task(RecurrenceFrequency? every, {DateTime? ended}) => Event(
          id: 'r1',
          title: 'Rent',
          description: '',
          category: EventCategory.event,
          priority: EventPriority.normal,
          when: const AllDayWhen(CalendarDate(2027, 1, 31)),
          recurrence: every == null ? null : RecurrenceRule(every),
          scope: EventScope.personal,
          createdBy: uid,
          createdAt: testNow.toUtc(),
          updatedAt: testNow.toUtc(),
          completedAt: ended,
        );

    await events.save(uid, task(RecurrenceFrequency.monthly));
    await sync();
    expect(onGoogle().single.rrule,
        'FREQ=MONTHLY;BYMONTHDAY=28,29,30,31;BYSETPOS=-1');

    await events.save(uid, task(RecurrenceFrequency.weekly));
    await sync();
    expect(onGoogle().single.rrule, 'FREQ=WEEKLY');

    await events.save(
        uid, task(RecurrenceFrequency.weekly, ended: DateTime.utc(2027, 3, 1)));
    await sync();
    expect(onGoogle().single.rrule, 'FREQ=WEEKLY;UNTIL=20270301');

    await events.save(uid, task(null));
    await sync();
    expect(onGoogle().single.rrule, isNull);
  });

  test('a to-do without a date stays out of the calendar', () async {
    await events.save(uid, makeEvent(uid: uid, when: const UndatedWhen()));
    await sync();
    expect(onGoogle(), isEmpty);
  });

  test('events far outside the window are not copied', () async {
    await events.save(
        uid, event(start: testNow.toUtc().add(const Duration(days: 800))));

    await sync();

    expect(google.entries, isEmpty);
  });

  test('a missing calendar deletes nothing', () async {
    google.put(theirs('g1'));
    await sync();
    google.list = const [];
    google.entries.clear();

    await expectLater(sync(), throwsA(isA<CalendarGoneFailure>()));

    expect(await live(), hasLength(1));
  });
}
