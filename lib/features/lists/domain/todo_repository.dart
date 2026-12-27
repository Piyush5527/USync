import '../../../core/errors/failure.dart';
import 'todo.dart';

/// Lists and their items. In Firebase mode the Security Rules decide who may
/// read and write.
abstract interface class TodoRepository {
  /// The user's own lists.
  Stream<List<TodoList>> watchOwned(String uid);

  /// Lists shared with a room the user is in.
  Stream<List<TodoList>> watchShared(String roomId);

  /// Null when the list is gone or no longer shared with the user.
  Stream<TodoList?> watchList(String listId);

  /// Oldest first.
  Stream<List<TodoItem>> watchItems(String listId);

  Future<void> saveList(TodoList list);

  Future<void> deleteList(String listId);

  Future<void> saveItem(String listId, TodoItem item);

  Future<void> deleteItem(String listId, String itemId);
}

final class ListFailure extends Failure {
  const ListFailure(
      [super.message = 'Could not save the list. You may no longer have '
          'access.']);
}
