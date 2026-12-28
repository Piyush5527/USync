import '../../../core/errors/failure.dart';
import '../../../core/time/calendar_date.dart';
import '../../../core/time/clock.dart';
import '../../../core/utils/id_generator.dart';
import 'event.dart';
import 'event_repository.dart';
import 'event_validator.dart';

class SaveEventUseCase {
  const SaveEventUseCase({
    required EventRepository repository,
    required EventValidator validator,
    required Clock clock,
    required IdGenerator ids,
  })  : _repository = repository,
        _validator = validator,
        _clock = clock,
        _ids = ids;

  final EventRepository _repository;
  final EventValidator _validator;
  final Clock _clock;
  final IdGenerator _ids;

  /// Creates a new event, or updates [existing] when given.
  Future<Event> call({
    required String uid,
    required EventDraft draft,
    Event? existing,
  }) async {
    if (existing != null && existing.createdBy != uid) {
      throw const PermissionDeniedFailure();
    }
    final errors = _validator.validate(draft, existing: existing);
    if (errors.isNotEmpty) throw EventValidationFailure(errors);

    final now = _clock.now().toUtc();
    // Taking the date away replaces the item, so that its calendar copy is
    // removed like any deleted event. Imported events keep their date.
    var previous = existing;
    if (previous != null && !previous.isUndated && draft.when is UndatedWhen) {
      if (previous.isFromGoogle) throw const PermissionDeniedFailure();
      await _repository.delete(uid, previous.id, now);
      previous = null;
    }
    // A new time or repeat means it has to be done again.
    final unchanged = previous?.when == draft.when &&
        previous?.recurrence == draft.recurrence;
    final event = Event(
      id: previous?.id ?? _ids.next(),
      title: draft.title.trim(),
      description: draft.description.trim(),
      category: draft.category,
      priority: draft.priority,
      when: draft.when,
      recurrence: draft.recurrence,
      scope: EventScope.personal,
      createdBy: previous?.createdBy ?? uid,
      createdAt: previous?.createdAt ?? now,
      updatedAt: now,
      completedAt: unchanged ? previous?.completedAt : null,
      doneThrough: unchanged ? previous?.doneThrough : null,
    );
    await _repository.save(uid, event);
    return event;
  }
}

class DeleteEventUseCase {
  const DeleteEventUseCase({
    required EventRepository repository,
    required Clock clock,
  })  : _repository = repository,
        _clock = clock;

  final EventRepository _repository;
  final Clock _clock;

  Future<void> call({required String uid, required String eventId}) =>
      _repository.delete(uid, eventId, _clock.now().toUtc());
}

/// Marks a task done, or not done again.
class SetEventDoneUseCase {
  const SetEventDoneUseCase({
    required EventRepository repository,
    required Clock clock,
  })  : _repository = repository,
        _clock = clock;

  final EventRepository _repository;
  final Clock _clock;

  /// With [occurrence], only that repeat of a repeating task is marked.
  Future<void> call({
    required String uid,
    required Event event,
    required bool done,
    CalendarDate? occurrence,
  }) async {
    if (event.createdBy != uid || event.category != EventCategory.event) {
      throw const PermissionDeniedFailure();
    }
    final now = _clock.now().toUtc();
    await _repository.save(
      uid,
      occurrence == null
          ? event.markDone(done, now)
          : event.markDoneThrough(done ? occurrence : null, now),
    );
  }
}
