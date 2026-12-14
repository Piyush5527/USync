import 'room.dart';

/// Read side of rooms. Rooms change only through [RoomActions].
abstract interface class RoomRepository {
  /// Rooms the user is an active member of.
  Stream<List<RoomMembership>> watchMyRooms(String uid);

  /// Emits null when the room does not exist or the user lost access.
  Stream<Room?> watchRoom(String roomId);

  /// Active members, host first.
  Stream<List<RoomMember>> watchMembers(String roomId);

  /// Host only.
  Stream<List<InviteSummary>> watchInvites(String roomId);
}
