import 'dart:async';

import '../../auth/domain/auth_repository.dart';
import '../../rooms/domain/room_repository.dart';
import '../domain/todo.dart';
import '../domain/todo_repository.dart';

/// Demo mode and tests. Follows the Security Rules; not a security boundary.
class InMemoryTodoRepository implements TodoRepository {
  InMemoryTodoRepository({
    required AppUser? Function() currentUser,
    required RoomRepository rooms,
  })  : _currentUser = currentUser,
        _rooms = rooms;

  final AppUser? Function() _currentUser;
  final RoomRepository _rooms;
  final _lists = <String, TodoList>{};
  final _items = <String, Map<String, TodoItem>>{};
  final _changes = StreamController<void>.broadcast();

  Stream<T> _watch<T>(T Function() read) => Stream.multi((controller) {
        controller.add(read());
        final sub = _changes.stream.listen((_) => controller.add(read()));
        controller.onCancel = sub.cancel;
      });

  @override
  Stream<List<TodoList>> watchOwned(String uid) => _watch(() => [
        for (final list in _lists.values)
          if (list.ownerUid == uid) list,
      ]);

  @override
  Stream<List<TodoList>> watchShared(String roomId) => _watch(() => [
        for (final list in _lists.values)
          if (list.roomId == roomId) list,
      ]);

  @override
  Stream<TodoList?> watchList(String listId) => _watch(() => _lists[listId]);

  @override
  Stream<List<TodoItem>> watchItems(String listId) =>
      _watch(() => (_items[listId]?.values.toList() ?? [])
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt)));

  @override
  Future<void> saveList(TodoList list) async {
    final me = _currentUser()?.uid;
    final old = _lists[list.id];
    if (me != list.ownerUid || (old != null && old.ownerUid != me)) {
      throw const ListFailure();
    }
    final roomId = list.roomId;
    if (roomId != null && !await _isMember(roomId, me!)) {
      throw const ListFailure();
    }
    _lists[list.id] = list;
    _changes.add(null);
  }

  @override
  Future<void> deleteList(String listId) async {
    if (_lists[listId]?.ownerUid != _currentUser()?.uid) {
      throw const ListFailure();
    }
    _lists.remove(listId);
    _items.remove(listId);
    _changes.add(null);
  }

  @override
  Future<void> saveItem(String listId, TodoItem item) async {
    await _requireEditor(listId);
    (_items[listId] ??= {})[item.id] = item;
    _changes.add(null);
  }

  @override
  Future<void> deleteItem(String listId, String itemId) async {
    await _requireEditor(listId);
    _items[listId]?.remove(itemId);
    _changes.add(null);
  }

  Future<bool> _isMember(String roomId, String uid) async =>
      (await _rooms.watchMembers(roomId).first).any((m) => m.uid == uid);

  Future<void> _requireEditor(String listId) async {
    final list = _lists[listId];
    final me = _currentUser()?.uid;
    if (list == null || me == null) throw const ListFailure();
    if (list.ownerUid == me) return;
    final roomId = list.roomId;
    if (roomId == null ||
        !await _isMember(roomId, me) ||
        list.accessOf(me) != ListAccess.edit) {
      throw const ListFailure();
    }
  }
}
