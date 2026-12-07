import 'event.dart';

/// Personal events of one user. Deleted events are hidden from reads.
abstract interface class EventRepository {
  Stream<List<Event>> watchEvents(String uid);

  Future<void> save(String uid, Event event);

  /// Soft delete: keeps a tombstone for later sync reconciliation.
  Future<void> delete(String uid, String eventId, DateTime at);
}
