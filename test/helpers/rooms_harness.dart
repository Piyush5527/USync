import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:usync/app/providers.dart';
import 'package:usync/features/auth/data/demo_auth_repository.dart';
import 'package:usync/features/auth/domain/auth_repository.dart';
import 'package:usync/features/rooms/data/in_memory_room_service.dart';
import 'package:usync/features/rooms/domain/room_failure.dart';

import 'fakes.dart';

AppUser person(String uid, String name) =>
    AppUser(uid: uid, displayName: name, email: '$uid@example.com');

/// An in-memory room backend whose acting user can be switched, so one test
/// can play host and members.
class RoomsHarness {
  RoomsHarness({AppUser? actor, FixedClock? clock})
      : actor = actor ?? DemoAuthRepository.demoUser,
        clock = clock ?? FixedClock(testNow) {
    service = InMemoryRoomService(
      currentUser: () => this.actor,
      clock: this.clock,
      ids: SequentialIdGenerator(),
    );
  }

  AppUser actor;
  final FixedClock clock;
  late final InMemoryRoomService service;

  List<Override> get overrides => [
        roomRepositoryProvider.overrideWithValue(service),
        roomActionsProvider.overrideWithValue(service),
      ];

  /// Runs [action] as [user], then restores the previous actor.
  Future<T> as<T>(AppUser user, Future<T> Function() action) async {
    final previous = actor;
    actor = user;
    try {
      return await action();
    } finally {
      actor = previous;
    }
  }
}

Future<void> expectRoomError(Future<Object?> future, RoomErrorCode code) async {
  try {
    await future;
  } on RoomFailure catch (e) {
    if (e.code != code) {
      throw StateError('Expected $code but got ${e.code}');
    }
    return;
  }
  throw StateError('Expected $code but the call succeeded');
}
