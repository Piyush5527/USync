import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/failure.dart';
import '../../../core/logging/app_logger.dart';
import '../domain/event.dart';
import '../domain/event_repository.dart';
import 'event_local_data_source.dart';
import 'firestore_event_codec.dart';

/// Personal events at `users/{uid}/personalEvents/{eventId}`.
class FirestoreEventRepository implements EventRepository {
  const FirestoreEventRepository(this._db, this._logger);

  /// Firestore completes writes only once the server confirms them, which
  /// never happens while offline. After this long the write is treated as
  /// queued locally; Firestore sends it when the connection returns.
  static const _writeAckTimeout = Duration(seconds: 5);

  final FirebaseFirestore _db;
  final AppLogger _logger;

  CollectionReference<JsonMap> _events(String uid) =>
      _db.collection('users').doc(uid).collection('personalEvents');

  @override
  Stream<List<Event>> watchEvents(String uid) {
    return _events(uid)
        .where('deletedAt', isNull: true)
        .snapshots()
        .map(_decodeAll)
        .handleError((Object e, StackTrace s) {
      _logger.error('events.watch_failed', e, s);
      throw _toFailure(e);
    });
  }

  @override
  Future<List<Event>> allEvents(String uid) async {
    // The server, so an empty offline cache is never taken as the truth.
    try {
      final snapshot =
          await _events(uid).get(const GetOptions(source: Source.server));
      return _decodeAll(snapshot);
    } on FirebaseException catch (e) {
      _logger.error('events.read_failed', e);
      throw _toFailure(e);
    }
  }

  @override
  Future<void> save(String uid, Event event) => _commit(
      _events(uid).doc(event.id).set(FirestoreEventCodec.encode(event)));

  @override
  Future<void> delete(String uid, String eventId, DateTime at) {
    final stamp = Timestamp.fromDate(at);
    return _commit(
      _events(uid)
          .doc(eventId)
          .update({'deletedAt': stamp, 'updatedAt': stamp}),
    );
  }

  List<Event> _decodeAll(QuerySnapshot<JsonMap> snapshot) {
    final events = <Event>[];
    var skipped = 0;
    for (final doc in snapshot.docs) {
      try {
        events.add(FirestoreEventCodec.decode(doc.data()));
      } on Object {
        skipped++;
      }
    }
    if (skipped > 0) _logger.info('events.skipped_malformed_records=$skipped');
    return events;
  }

  Future<void> _commit(Future<void> write) async {
    try {
      await write.timeout(_writeAckTimeout);
    } on TimeoutException {
      _logger.info('events.write_queued_offline');
    } on FirebaseException catch (e) {
      _logger.error('events.write_failed', e);
      throw _toFailure(e);
    }
  }

  Failure _toFailure(Object error) {
    if (error is FirebaseException) {
      switch (error.code) {
        case 'permission-denied':
          return const PermissionDeniedFailure();
        case 'not-found':
          return const NotFoundFailure();
      }
    }
    return const StorageFailure();
  }
}
