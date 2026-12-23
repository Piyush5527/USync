import 'package:flutter/foundation.dart';

import '../../events/domain/event.dart';

/// One notification to be shown at [fireAt].
@immutable
class Reminder {
  const Reminder({
    required this.key,
    required this.eventId,
    required this.attempt,
    required this.fireAt,
    required this.title,
    required this.priority,
  });

  /// Identifies one occurrence; shared by all its repeats.
  final String key;
  final String eventId;
  final int attempt;
  final DateTime fireAt;
  final String title;
  final EventPriority? priority;

  bool get repeats => repeatsFor(priority);

  int get id => reminderId(key, attempt);
}

/// Very High repeats like High until its full-screen alarm is built.
bool repeatsFor(EventPriority? priority) =>
    priority == EventPriority.high || priority == EventPriority.veryHigh;

const repeatEvery = Duration(minutes: 2);
const repeatWindow = Duration(minutes: 10);

/// At 0, 2, 4, 6 and 8 minutes.
final attemptsWhenRepeating = repeatWindow.inMinutes ~/ repeatEvery.inMinutes;

/// FNV-1a: the same in every app run, unlike `String.hashCode`.
int reminderId(String key, int attempt) {
  var hash = 0x811c9dc5;
  for (final unit in '$key#$attempt'.codeUnits) {
    hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
  }
  return hash & 0x7fffffff;
}
