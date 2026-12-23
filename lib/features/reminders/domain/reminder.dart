import 'package:flutter/foundation.dart';

import '../../events/domain/event.dart';

enum ReminderKind {
  single,
  repeat,

  /// Full-screen, ringing until dismissed or [alarmRingsFor] passes.
  alarm,

  /// Left behind when an alarm was not dismissed.
  missed,
}

/// One notification to be shown at [fireAt].
@immutable
class Reminder {
  const Reminder({
    required this.key,
    required this.eventId,
    required this.attempt,
    required this.fireAt,
    required this.title,
    required this.kind,
  });

  /// Identifies one occurrence; shared by all its repeats.
  final String key;
  final String eventId;
  final int attempt;
  final DateTime fireAt;
  final String title;
  final ReminderKind kind;

  int get id => reminderId(key, attempt);
}

bool repeatsFor(EventPriority? priority) => priority == EventPriority.high;

const alarmRingsFor = Duration(minutes: 2);
const repeatEvery = Duration(minutes: 2);
const repeatWindow = Duration(minutes: 10);

/// At 0, 2, 4, 6 and 8 minutes.
final attemptsWhenRepeating = repeatWindow.inMinutes ~/ repeatEvery.inMinutes;

DateTime startOfKey(String key) => DateTime.fromMillisecondsSinceEpoch(
      int.parse(key.substring(key.lastIndexOf('@') + 1)),
      isUtc: true,
    );

String eventIdOfKey(String key) => key.substring(0, key.lastIndexOf('@'));

/// FNV-1a: the same in every app run, unlike `String.hashCode`.
int reminderId(String key, int attempt) {
  var hash = 0x811c9dc5;
  for (final unit in '$key#$attempt'.codeUnits) {
    hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
  }
  return hash & 0x7fffffff;
}
