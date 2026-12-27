import '../../../core/errors/failure.dart';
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
    final event = Event(
      id: existing?.id ?? _ids.next(),
      title: draft.title.trim(),
      description: draft.description.trim(),
      category: draft.category,
      priority: draft.priority,
      when: draft.when,
      recurrence: draft.recurrence,
      scope: EventScope.personal,
      createdBy: existing?.createdBy ?? uid,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
      // A new time means it has to be done again.
      completedAt: existing?.when == draft.when ? existing?.completedAt : null,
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

  Future<void> call({
    required String uid,
    required Event event,
    required bool done,
  }) async {
    if (event.createdBy != uid || event.category != EventCategory.event) {
      throw const PermissionDeniedFailure();
    }
    await _repository.save(uid, event.markDone(done, _clock.now().toUtc()));
  }
}
