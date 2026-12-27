import 'dart:async';

import '../../auth/domain/auth_repository.dart';
import '../../rooms/data/in_memory_room_service.dart';
import '../../rooms/domain/room_repository.dart';
import '../domain/photo_service.dart';

/// Demo mode and tests.
class InMemoryPhotoService implements PhotoService {
  InMemoryPhotoService({
    required AppUser? Function() currentUser,
    required RoomRepository rooms,
  })  : _currentUser = currentUser,
        _rooms = rooms;

  final AppUser? Function() _currentUser;
  final RoomRepository _rooms;
  final _mine = <String, String>{};
  final _changes = StreamController<void>.broadcast();

  @override
  Stream<String?> watchMyPhoto(String uid) => Stream.multi((controller) {
        controller.add(_mine[uid]);
        final sub = _changes.stream.listen((_) => controller.add(_mine[uid]));
        controller.onCancel = sub.cancel;
      });

  @override
  Future<void> setMyPhoto(String? photo) async {
    final uid = _currentUser()?.uid;
    if (uid == null) return;
    photo == null ? _mine.remove(uid) : _mine[uid] = photo;
    final rooms = _rooms;
    if (rooms is InMemoryRoomService) rooms.setMemberPhoto(uid, photo);
    _changes.add(null);
  }

  @override
  Future<void> setRoomPhoto(String roomId, String? photo) async {
    final rooms = _rooms;
    if (rooms is InMemoryRoomService) rooms.setRoomPhoto(roomId, photo);
  }
}
