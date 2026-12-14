import '../../../core/errors/failure.dart';

/// Codes returned by the backend (see `docs/API_SPECIFICATION.md`).
enum RoomErrorCode {
  unauthenticated,
  permissionDenied,
  roomNotFound,
  inviteInvalid,
  inviteExpired,
  inviteRevoked,
  roomFull,
  alreadyMember,
  hostActionRequired,
  hostTransferRequired,
  rateLimited,
  invalidArgument,
  unavailable,
  serviceNotReady,
  unknown;

  String get message => switch (this) {
        unauthenticated => 'Sign in to continue.',
        permissionDenied => 'You do not have permission to do that.',
        roomNotFound => 'This room no longer exists.',
        inviteInvalid => 'This invitation code is not valid.',
        inviteExpired =>
          'This invitation has expired. Ask the host for a new one.',
        inviteRevoked => 'The host cancelled this invitation.',
        roomFull => 'This room already has the maximum of 6 members.',
        alreadyMember => 'You are already in this room.',
        hostActionRequired =>
          'The host cannot be removed. Transfer hosting first.',
        hostTransferRequired => 'Choose a new host before leaving the room.',
        rateLimited => 'Too many failed attempts. Try again in a few minutes.',
        invalidArgument => 'Check the details and try again.',
        unavailable => 'No connection. Check your internet and try again.',
        serviceNotReady => 'Rooms are not available yet. Try again later.',
        unknown => 'Something went wrong. Please try again.',
      };
}

class RoomFailure extends Failure {
  RoomFailure(this.code, [String? message]) : super(message ?? code.message);

  final RoomErrorCode code;
}
