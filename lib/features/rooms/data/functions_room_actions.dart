import 'package:cloud_functions/cloud_functions.dart';

import '../../../core/logging/app_logger.dart';
import '../domain/room.dart';
import '../domain/room_actions.dart';
import '../domain/room_failure.dart';

/// Maps a callable error to a failure the app can show.
RoomFailure roomFailureFrom(FirebaseFunctionsException e) {
  final details = e.details;
  final raw = details is Map ? details['code'] : null;
  final byCode = raw is String ? _codes[raw] : null;
  if (byCode != null) return RoomFailure(byCode);

  return RoomFailure(switch (e.code) {
    'unavailable' || 'deadline-exceeded' => RoomErrorCode.unavailable,
    'unauthenticated' => RoomErrorCode.unauthenticated,
    'permission-denied' => RoomErrorCode.permissionDenied,
    // The function itself was not found: backend not deployed.
    'not-found' => RoomErrorCode.serviceNotReady,
    _ => RoomErrorCode.unknown,
  });
}

const _codes = {
  'UNAUTHENTICATED': RoomErrorCode.unauthenticated,
  'PERMISSION_DENIED': RoomErrorCode.permissionDenied,
  'ROOM_NOT_FOUND': RoomErrorCode.roomNotFound,
  'INVITE_INVALID': RoomErrorCode.inviteInvalid,
  'INVITE_EXPIRED': RoomErrorCode.inviteExpired,
  'INVITE_REVOKED': RoomErrorCode.inviteRevoked,
  'ROOM_FULL': RoomErrorCode.roomFull,
  'ALREADY_MEMBER': RoomErrorCode.alreadyMember,
  'HOST_ACTION_REQUIRED': RoomErrorCode.hostActionRequired,
  'HOST_TRANSFER_REQUIRED': RoomErrorCode.hostTransferRequired,
  'RATE_LIMITED': RoomErrorCode.rateLimited,
  'INVALID_ARGUMENT': RoomErrorCode.invalidArgument,
};

/// Calls the Cloud Functions in `functions/`. Tokens and room names are never
/// logged.
class FunctionsRoomActions implements RoomActions {
  const FunctionsRoomActions(this._functions, this._logger);

  final FirebaseFunctions _functions;
  final AppLogger _logger;

  Future<Map<String, dynamic>> _call(
    String name,
    Map<String, Object?> data,
  ) async {
    try {
      final result = await _functions.httpsCallable(name).call<Object?>(data);
      return Map<String, dynamic>.from(result.data as Map);
    } on FirebaseFunctionsException catch (e) {
      _logger.error('rooms.$name.failed', e);
      throw roomFailureFrom(e);
    }
  }

  @override
  Future<String> createRoom(String name) async {
    final data = await _call('createRoom', {'name': name});
    return data['roomId'] as String;
  }

  @override
  Future<NewInvite> createInvite(String roomId) async {
    final data = await _call('createInvite', {'roomId': roomId});
    return NewInvite(
      inviteId: data['inviteId'] as String,
      token: data['token'] as String,
      expiresAt: DateTime.fromMillisecondsSinceEpoch(
        (data['expiresAtMillis'] as num).toInt(),
        isUtc: true,
      ),
    );
  }

  @override
  Future<void> revokeInvite(String roomId, String inviteId) =>
      _call('revokeInvite', {'roomId': roomId, 'inviteId': inviteId});

  @override
  Future<InvitePreview> previewInvite(String token) async {
    final data = await _call('previewInvite', {'token': token});
    return InvitePreview(
      roomId: data['roomId'] as String,
      roomName: data['roomName'] as String,
      hostName: data['hostName'] as String,
      memberCount: (data['memberCount'] as num).toInt(),
      isFull: data['isFull'] as bool,
      alreadyMember: data['alreadyMember'] as bool,
    );
  }

  @override
  Future<String> joinRoom(String token) async {
    final data = await _call('joinRoom', {'token': token});
    return data['roomId'] as String;
  }

  @override
  Future<void> leaveRoom(String roomId) =>
      _call('leaveRoom', {'roomId': roomId});

  @override
  Future<void> removeMember(String roomId, String memberUid) =>
      _call('removeRoomMember', {'roomId': roomId, 'memberUid': memberUid});

  @override
  Future<void> transferHost(String roomId, String newHostUid) =>
      _call('transferHost', {'roomId': roomId, 'newHostUid': newHostUid});
}
