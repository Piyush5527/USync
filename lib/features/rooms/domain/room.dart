import 'package:flutter/foundation.dart';

/// Mirrors the server limit; the server is authoritative.
const maxRoomMembers = 6;

enum RoomRole { host, member }

/// One row of "my rooms".
@immutable
class RoomMembership {
  const RoomMembership({
    required this.roomId,
    required this.name,
    required this.role,
    this.photoUrl,
  });

  final String roomId;
  final String name;
  final RoomRole role;
  final String? photoUrl;
}

@immutable
class Room {
  const Room({
    required this.id,
    required this.name,
    required this.hostUid,
    required this.memberCount,
    this.photoUrl,
  });

  final String id;
  final String name;
  final String hostUid;
  final int memberCount;
  final String? photoUrl;
}

/// Name and photo only; emails are never shared with room members.
@immutable
class RoomMember {
  const RoomMember({
    required this.uid,
    required this.displayName,
    required this.role,
    this.photoUrl,
  });

  final String uid;
  final String displayName;
  final String? photoUrl;
  final RoomRole role;

  bool get isHost => role == RoomRole.host;
}

/// What an invitee sees before confirming.
@immutable
class InvitePreview {
  const InvitePreview({
    required this.roomId,
    required this.roomName,
    required this.hostName,
    required this.memberCount,
    required this.isFull,
    required this.alreadyMember,
  });

  final String roomId;
  final String roomName;
  final String hostName;
  final int memberCount;
  final bool isFull;
  final bool alreadyMember;
}

/// Returned once when the host creates a code; the raw token is never stored.
@immutable
class NewInvite {
  const NewInvite({
    required this.inviteId,
    required this.token,
    required this.expiresAt,
  });

  final String inviteId;
  final String token;
  final DateTime expiresAt;
}

/// An invitation the host can see (without its token).
@immutable
class InviteSummary {
  const InviteSummary({
    required this.id,
    required this.expiresAt,
    required this.useCount,
    required this.isRevoked,
  });

  final String id;
  final DateTime expiresAt;
  final int useCount;
  final bool isRevoked;

  bool isActiveAt(DateTime now) => !isRevoked && expiresAt.isAfter(now);
}
