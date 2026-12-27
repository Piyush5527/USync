import '../../../core/errors/failure.dart';
import '../../../core/time/clock.dart';
import '../../../core/time/time_zone_service.dart';
import 'event.dart';

enum EventField { title, description, priority, when }

enum EventValidationError {
  titleRequired,
  titleTooLong,
  descriptionTooLong,
  priorityRequired,
  priorityNotAllowed,
  invalidTimeZone,
  inThePast,
}

class EventValidationFailure extends Failure {
  const EventValidationFailure(this.errors) : super('Check the event details.');

  final Map<EventField, EventValidationError> errors;
}

class EventValidator {
  const EventValidator(this._timeZones, this._clock);

  static const maxTitleLength = 120;
  static const maxDescriptionLength = 1000;

  final TimeZoneService _timeZones;
  final Clock _clock;

  /// [existing] is the event being edited, if any.
  Map<EventField, EventValidationError> validate(
    EventDraft draft, {
    Event? existing,
  }) {
    final errors = <EventField, EventValidationError>{};
    final title = draft.title.trim();

    if (title.isEmpty) {
      errors[EventField.title] = EventValidationError.titleRequired;
    } else if (title.length > maxTitleLength) {
      errors[EventField.title] = EventValidationError.titleTooLong;
    }

    if (draft.description.trim().length > maxDescriptionLength) {
      errors[EventField.description] = EventValidationError.descriptionTooLong;
    }

    switch (draft.category) {
      case EventCategory.event when draft.priority == null:
        errors[EventField.priority] = EventValidationError.priorityRequired;
      case EventCategory.occasion when draft.priority != null:
        errors[EventField.priority] = EventValidationError.priorityNotAllowed;
      default:
    }

    final when = draft.when;
    if (when is TimedWhen && !_timeZones.isValidZone(when.timeZone)) {
      errors[EventField.when] = EventValidationError.invalidTimeZone;
    } else if (_isNewPastTime(draft, existing)) {
      errors[EventField.when] = EventValidationError.inThePast;
    }
    return errors;
  }

  /// Occasions come round every year, so they may start in the past. A past
  /// event can still be edited as long as its time is left alone.
  bool _isNewPastTime(EventDraft draft, Event? existing) {
    if (draft.category != EventCategory.event) return false;
    if (existing != null &&
        existing.category == draft.category &&
        existing.when == draft.when) {
      return false;
    }
    final now = _clock.now();
    return switch (draft.when) {
      TimedWhen(:final startUtc) => startUtc.isBefore(now.toUtc()),
      AllDayWhen(:final date) =>
        date.isBefore(_timeZones.toWallTime(now, _timeZones.deviceZoneId).date),
    };
  }
}
