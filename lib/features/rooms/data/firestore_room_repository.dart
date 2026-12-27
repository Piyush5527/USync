import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/failure.dart';
import '../../../core/logging/app_logger.dart';
import '../domain/room.dart';
import '../domain/room_repository.dart';

typedef _Json = Map<String, dynamic>;

/// Reads rooms from Firestore. Security Rules limit reads to active members;
/// all writes go through Cloud Functions.
class FirestoreRoomRepository implements RoomRepository {
  const FirestoreRoomRepository(this._db, this._logger);

  final FirebaseFirestore _db;
  final AppLogger _logger;

  DocumentReference<_Json> _room(String roomId) =>
      _db.collection('rooms').doc(roomId);

  @override
  Stream<List<RoomMembership>> watchMyRooms(String uid) {
    return _db
        .collection('users')
        .doc(uid)
        .collection('roomMemberships')
        .snapshots()
        .map((snap) {
      final rooms = [
        for (final doc in snap.docs)
          RoomMembership(
            roomId: doc.id,
            name: doc.data()['name'] as String? ?? '',
            role: _role(doc.data()['role']),
            photoUrl: doc.data()['photoUrl'] as String?,
          ),
      ]..sort((a, b) => a.name.compareTo(b.name));
      return rooms;
    }).handleError(_onError);
  }

  @override
  Stream<Room?> watchRoom(String roomId) {
    return _room(roomId).snapshots().map((doc) {
      final data = doc.data();
      if (data == null) return null;
      return Room(
        id: doc.id,
        name: data['name'] as String? ?? '',
        hostUid: data['hostUid'] as String? ?? '',
        memberCount: (data['memberCount'] as num?)?.toInt() ?? 0,
        photoUrl: data['photoUrl'] as String?,
      );
    }).handleError(_onError);
  }

  @override
  Stream<List<RoomMember>> watchMembers(String roomId) {
    return _room(roomId)
        .collection('members')
        .where('status', isEqualTo: 'active')
        .snapshots()
        .map((snap) {
      final members = [
        for (final doc in snap.docs)
          RoomMember(
            uid: doc.id,
            displayName: doc.data()['displayName'] as String? ?? '',
            photoUrl: doc.data()['photoUrl'] as String?,
            role: _role(doc.data()['role']),
          ),
      ]..sort((a, b) {
          if (a.isHost != b.isHost) return a.isHost ? -1 : 1;
          return a.displayName.compareTo(b.displayName);
        });
      return members;
    }).handleError(_onError);
  }

  @override
  Stream<List<InviteSummary>> watchInvites(String roomId) {
    return _room(roomId).collection('invites').snapshots().map((snap) {
      return [
        for (final doc in snap.docs)
          InviteSummary(
            id: doc.id,
            expiresAt: (doc.data()['expiresAt'] as Timestamp).toDate(),
            useCount: (doc.data()['useCount'] as num?)?.toInt() ?? 0,
            isRevoked: doc.data()['revokedAt'] != null,
          ),
      ];
    }).handleError(_onError);
  }

  RoomRole _role(Object? value) =>
      value == 'host' ? RoomRole.host : RoomRole.member;

  Never _onError(Object error, StackTrace stack) {
    _logger.error('rooms.watch_failed', error, stack);
    if (error is FirebaseException && error.code == 'permission-denied') {
      throw const PermissionDeniedFailure();
    }
    throw const StorageFailure();
  }
}
