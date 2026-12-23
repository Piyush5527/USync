import 'message.dart';

/// Room messages. Writes run on trusted backend code and throw `RoomFailure`.
abstract interface class MessageRepository {
  /// A new id. Sending twice with one id stores one message.
  String newId();

  /// The latest messages [uid] may see, newest first.
  Stream<List<RoomMessage>> watch(String roomId, String uid);

  Future<void> send(
    String roomId, {
    required String id,
    required String text,
    required MessagePriority priority,
  });

  Future<void> markRead(String roomId, List<String> messageIds);
}

/// Registers this device for message notifications.
abstract interface class PushService {
  Future<void> register(String uid);

  /// Call before signing out.
  Future<void> unregister();

  /// The room on screen needs no notifications.
  set openRoomId(String? roomId);
}

class NoopPushService implements PushService {
  @override
  Future<void> register(String uid) async {}

  @override
  Future<void> unregister() async {}

  @override
  set openRoomId(String? roomId) {}
}
