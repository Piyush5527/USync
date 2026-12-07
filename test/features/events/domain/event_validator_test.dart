import 'package:flutter_test/flutter_test.dart';
import 'package:usync/core/time/calendar_date.dart';
import 'package:usync/features/events/domain/event.dart';
import 'package:usync/features/events/domain/event_validator.dart';

import '../../../helpers/fakes.dart';

void main() {
  final validator = EventValidator(testZones());
  const day = AllDayWhen(CalendarDate(2026, 12, 20));

  EventDraft draft({
    String title = 'Dinner',
    String description = '',
    EventCategory category = EventCategory.event,
    EventPriority? priority = EventPriority.normal,
    EventWhen when = day,
  }) =>
      EventDraft(
        title: title,
        description: description,
        category: category,
        priority: priority,
        when: when,
      );

  test('valid event and occasion pass', () {
    expect(validator.validate(draft()), isEmpty);
    expect(
      validator
          .validate(draft(category: EventCategory.occasion, priority: null)),
      isEmpty,
    );
  });

  test('title is required and trimmed', () {
    expect(validator.validate(draft(title: '   ')),
        {EventField.title: EventValidationError.titleRequired});
  });

  test('title and description length limits', () {
    expect(
      validator
          .validate(draft(title: 'x' * (EventValidator.maxTitleLength + 1))),
      {EventField.title: EventValidationError.titleTooLong},
    );
    expect(
      validator.validate(
          draft(description: 'x' * (EventValidator.maxDescriptionLength + 1))),
      {EventField.description: EventValidationError.descriptionTooLong},
    );
  });

  test('events need a priority; occasions must not have one', () {
    expect(validator.validate(draft(priority: null)),
        {EventField.priority: EventValidationError.priorityRequired});
    expect(
      validator.validate(draft(
          category: EventCategory.occasion, priority: EventPriority.high)),
      {EventField.priority: EventValidationError.priorityNotAllowed},
    );
  });

  test('timed events need a known IANA zone', () {
    final bad = draft(
      when: TimedWhen(startUtc: testNow, timeZone: 'Mars/Olympus'),
    );
    expect(validator.validate(bad),
        {EventField.when: EventValidationError.invalidTimeZone});
  });

  test('occasion drafts always recur yearly; events never do', () {
    expect(draft(category: EventCategory.occasion, priority: null).recurrence,
        RecurrenceRule.yearly);
    expect(draft().recurrence, isNull);
  });
}
