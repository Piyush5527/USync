import 'package:flutter_test/flutter_test.dart';
import 'package:usync/core/errors/failure.dart';
import 'package:usync/core/logging/app_logger.dart';
import 'package:usync/core/time/calendar_date.dart';
import 'package:usync/features/events/data/event_local_data_source.dart';
import 'package:usync/features/events/data/event_repository_impl.dart';
import 'package:usync/features/events/domain/event.dart';
import 'package:usync/features/events/domain/event_use_cases.dart';
import 'package:usync/features/events/domain/event_validator.dart';

import '../../../helpers/fakes.dart';

void main() {
  late FixedClock clock;
  late EventRepositoryImpl repo;
  late SaveEventUseCase save;
  late DeleteEventUseCase delete;

  setUp(() {
    clock = FixedClock(testNow);
    repo = EventRepositoryImpl(
        InMemoryEventLocalDataSource(), const SilentAppLogger());
    save = SaveEventUseCase(
      repository: repo,
      validator: EventValidator(testZones(), FixedClock(testNow)),
      clock: clock,
      ids: SequentialIdGenerator(),
    );
    delete = DeleteEventUseCase(repository: repo, clock: clock);
  });

  EventDraft eventDraft({String title = '  Dentist  '}) => EventDraft(
        title: title,
        description: ' bring forms ',
        category: EventCategory.event,
        priority: EventPriority.high,
        when: const AllDayWhen(CalendarDate(2026, 12, 20)),
      );

  test('creates an event with stamped metadata and trimmed text', () async {
    final event = await save(uid: 'u1', draft: eventDraft());

    expect(event.id, 'id-1');
    expect(event.title, 'Dentist');
    expect(event.description, 'bring forms');
    expect(event.createdBy, 'u1');
    expect(event.createdAt, testNow);
    expect(event.scope, EventScope.personal);
    expect(event.recurrence, isNull);
    expect((await repo.watchEvents('u1').first).single.id, 'id-1');
  });

  test('occasions are saved as yearly with no priority', () async {
    final event = await save(
      uid: 'u1',
      draft: const EventDraft(
        title: 'Anniversary',
        description: '',
        category: EventCategory.occasion,
        priority: null,
        when: AllDayWhen(CalendarDate(2015, 5, 4)),
      ),
    );
    expect(event.recurrence, RecurrenceRule.yearly);
    expect(event.priority, isNull);
  });

  test('invalid drafts are rejected and nothing is stored', () async {
    await expectLater(
      save(uid: 'u1', draft: eventDraft(title: ' ')),
      throwsA(isA<EventValidationFailure>()),
    );
    expect(await repo.watchEvents('u1').first, isEmpty);
  });

  test('update keeps id, creator and createdAt but bumps updatedAt', () async {
    final created = await save(uid: 'u1', draft: eventDraft());
    clock.value = testNow.add(const Duration(hours: 1));

    final updated = await save(
        uid: 'u1', draft: eventDraft(title: 'Dentist 2'), existing: created);

    expect(updated.id, created.id);
    expect(updated.createdAt, created.createdAt);
    expect(updated.updatedAt, clock.value);
    expect((await repo.watchEvents('u1').first).single.title, 'Dentist 2');
  });

  test("editing someone else's event is denied", () async {
    final theirs = makeEvent(uid: 'other');
    await expectLater(
      save(uid: 'u1', draft: eventDraft(), existing: theirs),
      throwsA(isA<PermissionDeniedFailure>()),
    );
  });

  test('delete removes the event from reads', () async {
    final created = await save(uid: 'u1', draft: eventDraft());
    await delete(uid: 'u1', eventId: created.id);
    expect(await repo.watchEvents('u1').first, isEmpty);
  });
}
