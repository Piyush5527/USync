import '../../../core/time/calendar_date.dart';
import '../domain/event.dart';

/// JSON shape follows `docs/DATABASE_SCHEMA.md` so a Firestore
/// implementation can reuse it.
abstract final class EventMapper {
  static Map<String, dynamic> toJson(Event e) {
    final when = e.when;
    return {
      'id': e.id,
      'title': e.title,
      'description': e.description,
      'category': e.category.name,
      'priority': e.priority == null ? null : _priorityToWire(e.priority!),
      'allDay': when is AllDayWhen,
      'date': when is AllDayWhen ? when.date.toIso() : null,
      'startAtUtc': when is TimedWhen ? when.startUtc.toIso8601String() : null,
      'timeZone': when is TimedWhen ? when.timeZone : null,
      'recurrenceRule': e.recurrence?.rrule,
      'scope': e.scope.name,
      'createdBy': e.createdBy,
      'createdAt': e.createdAt.toIso8601String(),
      'updatedAt': e.updatedAt.toIso8601String(),
      'deletedAt': e.deletedAt?.toIso8601String(),
      // Left out when not done, so older Firestore rules still accept it.
      if (e.completedAt != null)
        'completedAt': e.completedAt!.toIso8601String(),
      // Left out likewise.
      if (e.doneThrough != null) 'doneThrough': e.doneThrough!.toIso(),
    };
  }

  /// Throws on malformed input; callers decide how to handle bad records.
  static Event fromJson(Map<String, dynamic> json) {
    final allDay = json['allDay'] as bool;
    final startAt = json['startAtUtc'] as String?;
    final EventWhen when = allDay
        ? AllDayWhen(CalendarDate.parse(json['date'] as String))
        : startAt == null
            ? const UndatedWhen()
            : TimedWhen(
                startUtc: DateTime.parse(startAt).toUtc(),
                timeZone: json['timeZone'] as String,
              );
    final doneThrough = json['doneThrough'] as String?;
    final priority = json['priority'] as String?;
    final deletedAt = json['deletedAt'] as String?;
    final completedAt = json['completedAt'] as String?;
    return Event(
      id: json['id'] as String,
      title: json['title'] as String,
      description: json['description'] as String? ?? '',
      category: EventCategory.values.byName(json['category'] as String),
      priority: priority == null ? null : _priorityFromWire(priority),
      when: when,
      recurrence: RecurrenceRule.tryParse(json['recurrenceRule'] as String?),
      scope: EventScope.values.byName(json['scope'] as String),
      createdBy: json['createdBy'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String).toUtc(),
      updatedAt: DateTime.parse(json['updatedAt'] as String).toUtc(),
      deletedAt: deletedAt == null ? null : DateTime.parse(deletedAt).toUtc(),
      completedAt:
          completedAt == null ? null : DateTime.parse(completedAt).toUtc(),
      doneThrough: doneThrough == null ? null : CalendarDate.parse(doneThrough),
    );
  }

  static String _priorityToWire(EventPriority p) => switch (p) {
        EventPriority.normal => 'normal',
        EventPriority.high => 'high',
        EventPriority.veryHigh => 'very_high',
      };

  static EventPriority _priorityFromWire(String value) => switch (value) {
        'normal' => EventPriority.normal,
        'high' => EventPriority.high,
        'very_high' => EventPriority.veryHigh,
        _ => throw FormatException('Unknown priority', value),
      };
}
