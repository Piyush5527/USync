import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/room.dart';
import '../domain/room_actions.dart';

final myRoomsProvider = StreamProvider.autoDispose<List<RoomMembership>>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return const Stream.empty();
  return ref.watch(roomRepositoryProvider).watchMyRooms(user.uid);
});

final roomProvider = StreamProvider.autoDispose.family<Room?, String>(
  (ref, roomId) => ref.watch(roomRepositoryProvider).watchRoom(roomId),
);

final roomMembersProvider =
    StreamProvider.autoDispose.family<List<RoomMember>, String>(
  (ref, roomId) => ref.watch(roomRepositoryProvider).watchMembers(roomId),
);

/// Host only: the rules deny this read to everyone else.
final roomInvitesProvider =
    StreamProvider.autoDispose.family<List<InviteSummary>, String>(
  (ref, roomId) => ref.watch(roomRepositoryProvider).watchInvites(roomId),
);

final roomCommandsProvider =
    AsyncNotifierProvider.autoDispose<RoomCommands, void>(RoomCommands.new);

/// Runs room commands and exposes loading and error state to the UI.
class RoomCommands extends AutoDisposeAsyncNotifier<void> {
  @override
  Future<void> build() async {}

  /// Returns the command's result, or null if it failed (see `state.error`).
  Future<T?> run<T>(Future<T> Function(RoomActions actions) command) async {
    state = const AsyncLoading();
    final result = await AsyncValue.guard(
      () => command(ref.read(roomActionsProvider)),
    );
    state = result.hasError
        ? AsyncError(result.error!, result.stackTrace ?? StackTrace.empty)
        : const AsyncData(null);
    return result.valueOrNull;
  }

  Future<bool> runVoid(
      Future<void> Function(RoomActions actions) command) async {
    final done = await run((actions) async {
      await command(actions);
      return true;
    });
    return done ?? false;
  }
}
