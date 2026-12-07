import 'package:flutter_test/flutter_test.dart';
import 'package:usync/core/errors/failure.dart';
import 'package:usync/core/logging/app_logger.dart';
import 'package:usync/core/time/calendar_date.dart';
import 'package:usync/features/events/data/event_local_data_source.dart';
import 'package:usync/features/events/data/event_mapper.dart';
import 'package:usync/features/events/data/event_repository_impl.dart';
import 'package:usync/features/events/domain/event.dart';

import '../../../helpers/fakes.dart';

class _FailingSource implements EventLocalDataSource {
  @override
  Future<List<JsonMap>> readAll(String uid) async =>
      throw const StorageFailure();

  @override
  Future<void> writeAll(String uid, List<JsonMap> events) async {}
}

void main() {
  late InMemoryEventLocalDataSource source;
  late EventRepositoryImpl repo;

  setUp(() {
    source = InMemoryEventLocalDataSource();
    repo = EventRepositoryImpl(source, const SilentAppLogger());
  });

  group('mapper', () {
    test('round trips all-day occasion', () {
      final event = makeEvent(
          category: EventCategory.occasion,
          when: const AllDayWhen(CalendarDate(1990, 12, 25)));
      final copy = EventMapper.fromJson(EventMapper.toJson(event));
      expect(copy.when, event.when);
      expect(copy.recurrence, RecurrenceRule.yearly);
      expect(copy.priority, isNull);
    });

    test('round trips timed event with very_high priority', () {
      final event = makeEvent(
        priority: EventPriority.veryHigh,
        when: TimedWhen(startUtc: testNow, timeZone: 'Asia/Kolkata'),
      );
      final json = EventMapper.toJson(event);
      expect(json['priority'], 'very_high');
      final copy = EventMapper.fromJson(json);
      expect(copy.priority, EventPriority.veryHigh);
      expect(copy.when, event.when);
    });
  });

  test('emits current events, then updates after save', () async {
    final emissions = <List<Event>>[];
    final sub = repo.watchEvents('u1').listen(emissions.add);
    await pumpEventQueue();
    expect(emissions.last, isEmpty);

    await repo.save('u1', makeEvent(id: 'a'));
    await pumpEventQueue();
    expect(emissions.last.map((e) => e.id), ['a']);
    await sub.cancel();
  });

  test('save with an existing id replaces the event', () async {
    await repo.save('u1', makeEvent(id: 'a', title: 'Old'));
    await repo.save('u1', makeEvent(id: 'a', title: 'New'));
    final events = await repo.watchEvents('u1').first;
    expect(events.map((e) => e.title), ['New']);
  });

  test('delete hides the event but keeps a tombstone', () async {
    await repo.save('u1', makeEvent(id: 'a'));
    await repo.delete('u1', 'a', testNow);

    expect(await repo.watchEvents('u1').first, isEmpty);
    final raw = await source.readAll('u1');
    expect(raw.single['deletedAt'], isNotNull);
  });

  test('deleting an unknown event fails', () async {
    expect(
        repo.delete('u1', 'missing', testNow), throwsA(isA<NotFoundFailure>()));
  });

  test("a user can never see another user's events", () async {
    await repo.save('u1', makeEvent(id: 'mine'));
    expect(await repo.watchEvents('u2').first, isEmpty);
    expect(repo.delete('u2', 'mine', testNow), throwsA(isA<NotFoundFailure>()));
    expect((await repo.watchEvents('u1').first).single.id, 'mine');
  });

  test('data survives a new repository instance', () async {
    await repo.save('u1', makeEvent(id: 'a'));
    final reopened = EventRepositoryImpl(source, const SilentAppLogger());
    expect((await reopened.watchEvents('u1').first).single.id, 'a');
  });

  test('malformed records are skipped, valid ones still load', () async {
    await source.writeAll('u1', [
      EventMapper.toJson(makeEvent(id: 'good')),
      {'id': 'broken'},
    ]);
    final events = await repo.watchEvents('u1').first;
    expect(events.map((e) => e.id), ['good']);
  });

  test('a storage failure surfaces as a stream error', () async {
    final failing =
        EventRepositoryImpl(_FailingSource(), const SilentAppLogger());
    expect(failing.watchEvents('u1').first, throwsA(isA<StorageFailure>()));
  });
}
