import '../../../core/errors/failure.dart';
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
}

class EventValidationFailure extends Failure {
  const EventValidationFailure(this.errors) : super('Check the event details.');

  final Map<EventField, EventValidationError> errors;
}

class EventValidator {
  const EventValidator(this._timeZones);

  static const maxTitleLength = 120;
  static const maxDescriptionLength = 1000;

  final TimeZoneService _timeZones;

  Map<EventField, EventValidationError> validate(EventDraft draft) {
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
    }
    return errors;
  }
}
