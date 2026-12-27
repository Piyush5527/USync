import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/failure.dart';
import '../../../core/logging/app_logger.dart';
import '../domain/todo.dart';
import '../domain/todo_repository.dart';

typedef _Json = Map<String, dynamic>;

/// `lists/{id}` with an `items` subcollection, written directly by the app;
/// `firestore.rules` enforces owner, room membership and edit access. Titles
/// and item text are never logged.
class FirestoreTodoRepository implements TodoRepository {
  const FirestoreTodoRepository(this._db, this._logger);

  final FirebaseFirestore _db;
  final AppLogger _logger;

  /// Offline writes are kept by Firestore and sent later.
  static const _ack = Duration(seconds: 5);

  CollectionReference<_Json> get _lists => _db.collection('lists');

  CollectionReference<_Json> _itemsOf(String listId) =>
      _lists.doc(listId).collection('items');

  @override
  Stream<List<TodoList>> watchOwned(String uid) =>
      _query(_lists.where('ownerUid', isEqualTo: uid));

  @override
  Stream<List<TodoList>> watchShared(String roomId) =>
      _query(_lists.where('roomId', isEqualTo: roomId));

  Stream<List<TodoList>> _query(Query<_Json> query) => query
      .snapshots()
      .map((snap) => [
            for (final doc in snap.docs) _list(doc.id, doc.data()),
          ])
      .handleError(_onError);

  @override
  Stream<TodoList?> watchList(String listId) => _lists
          .doc(listId)
          .snapshots()
          .map((doc) => doc.data() == null ? null : _list(doc.id, doc.data()!))
          // Losing access looks the same as the list being deleted.
          .transform(StreamTransformer.fromHandlers(
        handleError: (error, stack, sink) {
          if (error is FirebaseException && error.code == 'permission-denied') {
            sink.add(null);
          } else {
            sink.addError(const StorageFailure(), stack);
          }
        },
      ));

  @override
  Stream<List<TodoItem>> watchItems(String listId) => _itemsOf(listId)
      .orderBy('createdAt')
      .snapshots()
      .map((snap) => [
            for (final doc in snap.docs)
              TodoItem(
                id: doc.id,
                text: doc.data()['text'] as String? ?? '',
                done: doc.data()['done'] as bool? ?? false,
                createdBy: doc.data()['createdBy'] as String? ?? '',
                createdAt: _date(doc.data()['createdAt']),
                updatedAt: _date(doc.data()['updatedAt']),
              ),
          ])
      .handleError(_onError);

  @override
  Future<void> saveList(TodoList list) => _write(_lists.doc(list.id).set({
        'title': list.title,
        'ownerUid': list.ownerUid,
        'ownerName': list.ownerName,
        'roomId': list.roomId,
        'defaultAccess': list.defaultAccess.name,
        'access': {
          for (final entry in list.access.entries) entry.key: entry.value.name,
        },
        'createdAt': Timestamp.fromDate(list.createdAt),
        'updatedAt': Timestamp.fromDate(list.updatedAt),
      }));

  @override
  Future<void> deleteList(String listId) async {
    try {
      final items = await _itemsOf(listId).get();
      // Items first: their rules read the list.
      for (var i = 0; i < items.docs.length; i += 400) {
        final batch = _db.batch();
        for (final doc in items.docs.skip(i).take(400)) {
          batch.delete(doc.reference);
        }
        await _write(batch.commit());
      }
    } on FirebaseException catch (e) {
      _onError(e, StackTrace.current);
    }
    await _write(_lists.doc(listId).delete());
  }

  @override
  Future<void> saveItem(String listId, TodoItem item) =>
      _write(_itemsOf(listId).doc(item.id).set({
        'text': item.text,
        'done': item.done,
        'createdBy': item.createdBy,
        'createdAt': Timestamp.fromDate(item.createdAt),
        'updatedAt': Timestamp.fromDate(item.updatedAt),
      }));

  @override
  Future<void> deleteItem(String listId, String itemId) =>
      _write(_itemsOf(listId).doc(itemId).delete());

  Future<void> _write(Future<void> write) async {
    try {
      await write.timeout(_ack, onTimeout: () {});
    } on FirebaseException catch (e) {
      _logger.error('lists.write_failed:${e.code}', e);
      throw const ListFailure();
    }
  }

  TodoList _list(String id, _Json data) => TodoList(
        id: id,
        title: data['title'] as String? ?? '',
        ownerUid: data['ownerUid'] as String? ?? '',
        ownerName: data['ownerName'] as String? ?? '',
        createdAt: _date(data['createdAt']),
        updatedAt: _date(data['updatedAt']),
        roomId: data['roomId'] as String?,
        defaultAccess: _access(data['defaultAccess']),
        access: {
          for (final entry in (data['access'] as Map? ?? const {}).entries)
            entry.key as String: _access(entry.value),
        },
      );

  ListAccess _access(Object? value) =>
      value == 'edit' ? ListAccess.edit : ListAccess.view;

  DateTime _date(Object? value) =>
      value is Timestamp ? value.toDate().toUtc() : DateTime.utc(1970);

  Never _onError(Object error, StackTrace stack) {
    _logger.error('lists.watch_failed', error, stack);
    if (error is FirebaseException && error.code == 'permission-denied') {
      throw const PermissionDeniedFailure();
    }
    throw const StorageFailure();
  }
}
