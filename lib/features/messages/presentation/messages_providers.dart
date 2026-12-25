import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/message.dart';

final messagesProvider =
    StreamProvider.autoDispose.family<List<RoomMessage>, String>((ref, roomId) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return const Stream.empty();
  return ref.watch(messageRepositoryProvider).watch(roomId, user.uid);
});

/// So a refused notification prompt is not repeated on every room.
final askedMessagePermissionProvider = StateProvider<bool>((ref) => false);
