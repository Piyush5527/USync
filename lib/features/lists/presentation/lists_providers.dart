import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../rooms/presentation/rooms_providers.dart';
import '../domain/todo.dart';

final _ownedListsProvider = StreamProvider.autoDispose<List<TodoList>>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return const Stream.empty();
  return ref.watch(todoRepositoryProvider).watchOwned(user.uid);
});

final _roomListsProvider =
    StreamProvider.autoDispose.family<List<TodoList>, String>(
  (ref, roomId) => ref.watch(todoRepositoryProvider).watchShared(roomId),
);

typedef ListGroups = ({List<TodoList> mine, List<TodoList> shared});

/// The user's lists, and the ones others shared with their rooms.
final listGroupsProvider = Provider.autoDispose<AsyncValue<ListGroups>>((ref) {
  final uid = ref.watch(currentUserProvider)?.uid;
  final rooms = ref.watch(myRoomsProvider).valueOrNull ?? const [];
  final shared = <TodoList>[
    for (final room in rooms)
      for (final list
          in ref.watch(_roomListsProvider(room.roomId)).valueOrNull ??
              const <TodoList>[])
        if (list.ownerUid != uid) list,
  ]..sort((a, b) => a.title.compareTo(b.title));
  return ref.watch(_ownedListsProvider).whenData((mine) => (
        mine: [...mine]..sort((a, b) => a.title.compareTo(b.title)),
        shared: shared,
      ));
});

final todoListProvider = StreamProvider.autoDispose.family<TodoList?, String>(
  (ref, listId) => ref.watch(todoRepositoryProvider).watchList(listId),
);

final todoItemsProvider =
    StreamProvider.autoDispose.family<List<TodoItem>, String>(
  (ref, listId) => ref.watch(todoRepositoryProvider).watchItems(listId),
);
