import 'package:flutter/material.dart';

import '../../../core/time/calendar_date.dart';
import '../domain/event.dart';
import '../domain/event_validator.dart';

extension EventPriorityLabels on EventPriority {
  String get label => switch (this) {
        EventPriority.normal => 'Normal',
        EventPriority.high => 'High',
        EventPriority.veryHigh => 'Very high',
      };

  IconData get icon => switch (this) {
        EventPriority.normal => Icons.notifications_none,
        EventPriority.high => Icons.priority_high,
        EventPriority.veryHigh => Icons.alarm,
      };

  String get behavior => switch (this) {
        EventPriority.normal => 'One reminder at the scheduled time.',
        EventPriority.high =>
          'Repeats every 2 minutes until you press Done (10 minutes at most).',
        EventPriority.veryHigh =>
          'No snooze. Tries an alarm-style full-screen alert where your '
              'device and settings allow it.',
      };
}

extension RecurrenceLabels on RecurrenceFrequency? {
  String get label => switch (this) {
        null => 'Never',
        RecurrenceFrequency.daily => 'Every day',
        RecurrenceFrequency.weekly => 'Every week',
        RecurrenceFrequency.monthly => 'Every month',
        RecurrenceFrequency.yearly => 'Every year',
      };
}

extension EventCategoryLabels on EventCategory {
  String get label => switch (this) {
        EventCategory.occasion => 'Occasion',
        EventCategory.event => 'Event',
      };
}

String validationMessage(EventValidationError error) => switch (error) {
      EventValidationError.titleRequired => 'Enter a title.',
      EventValidationError.titleTooLong =>
        'Keep the title under ${EventValidator.maxTitleLength} characters.',
      EventValidationError.descriptionTooLong =>
        'Keep the description under ${EventValidator.maxDescriptionLength} characters.',
      EventValidationError.priorityRequired => 'Choose a priority.',
      EventValidationError.dateRequired => 'An occasion needs a date.',
      EventValidationError.invalidTimeZone => 'This time zone is not valid.',
      EventValidationError.inThePast =>
        'This has already passed. Choose a later date or time.',
    };

String formatDate(BuildContext context, CalendarDate date,
    {bool full = false}) {
  final l10n = MaterialLocalizations.of(context);
  final value = DateTime(date.year, date.month, date.day);
  return full ? l10n.formatFullDate(value) : l10n.formatMediumDate(value);
}

String formatTime(BuildContext context, int hour, int minute) {
  return MaterialLocalizations.of(context).formatTimeOfDay(
    TimeOfDay(hour: hour, minute: minute),
    alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
  );
}

/// Today / Tomorrow / In N days, or the date once it is further away.
String relativeDay(
    BuildContext context, CalendarDate date, CalendarDate today) {
  final days = today.daysUntil(date);
  return switch (days) {
    0 => 'Today',
    1 => 'Tomorrow',
    < 0 => formatDate(context, date),
    <= 30 => 'In $days days',
    _ => formatDate(context, date),
  };
}
