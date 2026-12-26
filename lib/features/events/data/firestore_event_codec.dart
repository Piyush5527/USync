import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/event.dart';
import 'event_local_data_source.dart';
import 'event_mapper.dart';

/// Same shape as [EventMapper], but date-times are stored as Firestore
/// `Timestamp`s (see `docs/DATABASE_SCHEMA.md`).
abstract final class FirestoreEventCodec {
  static const _timestampFields = [
    'startAtUtc',
    'createdAt',
    'updatedAt',
    'deletedAt',
    'completedAt',
  ];

  static JsonMap encode(Event event) {
    final json = EventMapper.toJson(event);
    for (final key in _timestampFields) {
      if (!json.containsKey(key)) continue;
      final value = json[key] as String?;
      json[key] =
          value == null ? null : Timestamp.fromDate(DateTime.parse(value));
    }
    return json;
  }

  /// Throws on malformed documents; callers decide how to handle them.
  static Event decode(JsonMap data) {
    final json = {...data};
    for (final key in _timestampFields) {
      final value = json[key];
      json[key] =
          value is Timestamp ? value.toDate().toUtc().toIso8601String() : null;
    }
    return EventMapper.fromJson(json);
  }
}
