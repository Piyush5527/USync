import 'dart:async';
import 'dart:math';

import '../../../core/time/clock.dart';
import '../../../core/utils/id_generator.dart';
import '../../auth/domain/auth_repository.dart';
import '../domain/invite_code.dart';
import '../domain/room.dart';
import '../domain/room_actions.dart';
import '../domain/room_failure.dart';
import '../domain/room_name.dart';
import '../domain/room_repository.dart';

enum _Status { active, left, removed }

class _Member {
  _Member(this.uid, this.name, this.photoUrl, this.role);

  final String uid;
  final String name;
  String? photoUrl;
  RoomRole role;
  _Status status = _Status.active;
  DateTime? removedAt;
}

class _Invite {
  _Invite(this.id, this.secret, this.createdAt, this.expiresAt);

  final String id;
  final String secret;
  final DateTime createdAt;
  final DateTime expiresAt;
  bool revoked = false;
  int useCount = 0;
}

class _Room {
  _Room(this.id, this.name, this.hostUid);

  final String id;
  final String name;
  String hostUid;
  String? photoUrl;
  bool active = true;
  final members = <String, _Member>{};
  final invites = <String, _Invite>{};

  int get memberCount =>
      members.values.where((m) => m.status == _Status.active).length;
}

/// Local stand-in for the Cloud Functions backend. It follows the same rules
/// (6-member cap, host-only actions, invite expiry and revocation) and serves
/// demo mode and tests. It is not a security boundary.
class InMemoryRoomService implements RoomRepository, RoomActions {
  InMemoryRoomService({
    required AppUser? Function() currentUser,
    required Clock clock,
    required IdGenerator ids,
  })  : _currentUser = currentUser,
        _clock = clock,
        _ids = ids;

  static const inviteLifetime = Duration(days: 7);

  final AppUser? Function() _currentUser;
  final Clock _clock;
  final IdGenerator _ids;
  final _rooms = <String, _Room>{};
  final _changes = StreamController<void>.broadcast();

  AppUser get _me {
    final user = _currentUser();
    if (user == null) throw RoomFailure(RoomErrorCode.unauthenticated);
    return user;
  }

  Stream<T> _watch<T>(T Function() read) => Stream.multi((controller) {
        controller.add(read());
        final sub = _changes.stream.listen((_) => controller.add(read()));
        controller.onCancel = sub.cancel;
      });

  void _notify() => _changes.add(null);

  /// What `setProfilePhoto` copies into rooms.
  void setMemberPhoto(String uid, String? photo) {
    for (final room in _rooms.values) {
      room.members[uid]?.photoUrl = photo;
    }
    _notify();
  }

  /// Any active member may change the room's photo.
  void setRoomPhoto(String roomId, String? photo) {
    final room = _room(roomId);
    if (!room.active || room.members[_me.uid]?.status != _Status.active) {
      throw RoomFailure(RoomErrorCode.permissionDenied);
    }
    room.photoUrl = photo;
    _notify();
  }

  _Room _room(String roomId) {
    final room = _rooms[roomId];
    if (room == null) throw RoomFailure(RoomErrorCode.roomNotFound);
    return room;
  }

  _Room _hostedRoom(String roomId) {
    final room = _room(roomId);
    if (!room.active || room.hostUid != _me.uid) {
      throw RoomFailure(RoomErrorCode.permissionDenied);
    }
    return room;
  }

  // Reads

  @override
  Stream<List<RoomMembership>> watchMyRooms(String uid) => _watch(() {
        final result = <RoomMembership>[];
        for (final room in _rooms.values) {
          final member = room.members[uid];
          if (member?.status == _Status.active && room.active) {
            result.add(RoomMembership(
              roomId: room.id,
              name: room.name,
              role: member!.role,
              photoUrl: room.photoUrl,
            ));
          }
        }
        result.sort((a, b) => a.name.compareTo(b.name));
        return result;
      });

  @override
  Stream<Room?> watchRoom(String roomId) => _watch(() {
        final room = _rooms[roomId];
        final uid = _currentUser()?.uid;
        if (room == null || uid == null) return null;
        if (room.members[uid]?.status != _Status.active) return null;
        return Room(
          id: room.id,
          name: room.name,
          hostUid: room.hostUid,
          memberCount: room.memberCount,
          photoUrl: room.photoUrl,
        );
      });

  @override
  Stream<List<RoomMember>> watchMembers(String roomId) => _watch(() {
        final room = _rooms[roomId];
        final uid = _currentUser()?.uid;
        if (room == null || uid == null) return const <RoomMember>[];
        if (room.members[uid]?.status != _Status.active) {
          return const <RoomMember>[];
        }
        final members = [
          for (final m in room.members.values)
            if (m.status == _Status.active)
              RoomMember(
                uid: m.uid,
                displayName: m.name,
                photoUrl: m.photoUrl,
                role: m.role,
              ),
        ]..sort((a, b) {
            if (a.isHost != b.isHost) return a.isHost ? -1 : 1;
            return a.displayName.compareTo(b.displayName);
          });
        return members;
      });

  @override
  Stream<List<InviteSummary>> watchInvites(String roomId) => _watch(() {
        final room = _rooms[roomId];
        if (room == null || room.hostUid != _currentUser()?.uid) {
          return const <InviteSummary>[];
        }
        return [
          for (final i in room.invites.values)
            InviteSummary(
              id: i.id,
              expiresAt: i.expiresAt,
              useCount: i.useCount,
              isRevoked: i.revoked,
            ),
        ];
      });

  // Commands

  @override
  Future<String> createRoom(String name) async {
    final me = _me;
    if (validateRoomName(name) != null) {
      throw RoomFailure(RoomErrorCode.invalidArgument);
    }
    final room = _Room(_ids.next(), name.trim(), me.uid);
    room.members[me.uid] =
        _Member(me.uid, me.displayName, me.photoUrl, RoomRole.host);
    _rooms[room.id] = room;
    _notify();
    return room.id;
  }

  @override
  Future<NewInvite> createInvite(String roomId) async {
    final room = _hostedRoom(roomId);
    final now = _clock.now();
    final invite =
        _Invite(_ids.next(), _newCode(), now, now.add(inviteLifetime));
    room.invites[invite.id] = invite;
    _notify();
    return NewInvite(
      inviteId: invite.id,
      token: invite.secret,
      expiresAt: invite.expiresAt,
    );
  }

  @override
  Future<void> revokeInvite(String roomId, String inviteId) async {
    final room = _hostedRoom(roomId);
    final invite = room.invites[inviteId];
    if (invite == null) throw RoomFailure(RoomErrorCode.inviteInvalid);
    invite.revoked = true;
    _notify();
  }

  static final _random = Random.secure();

  String _newCode() => [
        for (var i = 0; i < inviteCodeLength; i++)
          inviteCodeAlphabet[_random.nextInt(inviteCodeAlphabet.length)],
      ].join();

  ({_Room room, _Invite invite}) _checkToken(String token) {
    final code = normalizeInviteCode(token);
    final found = [
      for (final room in _rooms.values)
        for (final invite in room.invites.values)
          if (invite.secret == code) (room: room, invite: invite),
    ].firstOrNull;
    if (found == null) throw RoomFailure(RoomErrorCode.inviteInvalid);
    final (:room, :invite) = found;
    if (invite.revoked) throw RoomFailure(RoomErrorCode.inviteRevoked);
    if (!invite.expiresAt.isAfter(_clock.now())) {
      throw RoomFailure(RoomErrorCode.inviteExpired);
    }
    if (!room.active) throw RoomFailure(RoomErrorCode.inviteInvalid);
    return (room: room, invite: invite);
  }

  @override
  Future<InvitePreview> previewInvite(String token) async {
    final me = _me;
    final (:room, invite: _) = _checkToken(token);
    return InvitePreview(
      roomId: room.id,
      roomName: room.name,
      hostName: room.members[room.hostUid]?.name ?? '',
      memberCount: room.memberCount,
      isFull: room.memberCount >= maxRoomMembers,
      alreadyMember: room.members[me.uid]?.status == _Status.active,
    );
  }

  @override
  Future<String> joinRoom(String token) async {
    final me = _me;
    final (:room, :invite) = _checkToken(token);
    final previous = room.members[me.uid];
    if (previous?.status == _Status.active) {
      throw RoomFailure(RoomErrorCode.alreadyMember);
    }
    final removedAt = previous?.removedAt;
    if (previous?.status == _Status.removed &&
        removedAt != null &&
        !invite.createdAt.isAfter(removedAt)) {
      throw RoomFailure(RoomErrorCode.inviteInvalid);
    }
    if (room.memberCount >= maxRoomMembers) {
      throw RoomFailure(RoomErrorCode.roomFull);
    }
    room.members[me.uid] =
        _Member(me.uid, me.displayName, me.photoUrl, RoomRole.member);
    invite.useCount++;
    _notify();
    return room.id;
  }

  @override
  Future<void> leaveRoom(String roomId) async {
    final me = _me;
    final room = _room(roomId);
    final member = room.members[me.uid];
    if (member?.status != _Status.active) {
      throw RoomFailure(RoomErrorCode.permissionDenied);
    }
    if (member!.role == RoomRole.host) {
      if (room.memberCount > 1) {
        throw RoomFailure(RoomErrorCode.hostTransferRequired);
      }
      room.active = false;
    }
    member.status = _Status.left;
    _notify();
  }

  @override
  Future<void> removeMember(String roomId, String memberUid) async {
    final me = _me;
    final room = _hostedRoom(roomId);
    if (memberUid == me.uid) {
      throw RoomFailure(RoomErrorCode.hostActionRequired);
    }
    final target = room.members[memberUid];
    if (target?.status != _Status.active) {
      throw RoomFailure(RoomErrorCode.invalidArgument);
    }
    target!
      ..status = _Status.removed
      ..removedAt = _clock.now();
    _notify();
  }

  @override
  Future<void> transferHost(String roomId, String newHostUid) async {
    final me = _me;
    final room = _hostedRoom(roomId);
    final target = room.members[newHostUid];
    if (newHostUid == me.uid || target?.status != _Status.active) {
      throw RoomFailure(RoomErrorCode.invalidArgument);
    }
    room.hostUid = newHostUid;
    room.members[me.uid]!.role = RoomRole.member;
    target!.role = RoomRole.host;
    _notify();
  }
}
