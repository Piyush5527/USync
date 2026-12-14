import 'room.dart';

/// Commands that run on trusted backend code. The app never writes room data
/// itself, so capacity, tokens and host rules cannot be bypassed from here.
/// Every method throws a `RoomFailure` on error.
abstract interface class RoomActions {
  /// Returns the new room id. The caller becomes the host.
  Future<String> createRoom(String name);

  Future<NewInvite> createInvite(String roomId);

  Future<void> revokeInvite(String roomId, String inviteId);

  /// Validates a token without joining.
  Future<InvitePreview> previewInvite(String token);

  /// Returns the joined room id.
  Future<String> joinRoom(String token);

  Future<void> leaveRoom(String roomId);

  Future<void> removeMember(String roomId, String memberUid);

  Future<void> transferHost(String roomId, String newHostUid);
}
