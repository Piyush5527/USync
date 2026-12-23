import 'dart:async';

import '../../../core/time/clock.dart';
import '../../../core/utils/id_generator.dart';
import '../../auth/domain/auth_repository.dart';
import '../../rooms/domain/room_failure.dart';
import '../../rooms/domain/room_repository.dart';
import '../domain/message.dart';
import '../domain/message_repository.dart';

/// Demo mode and tests. Follows the backend's rules; not a security boundary.
class InMemoryMessageRepository implements MessageRepository {
  InMemoryMessageRepository({
    required AppUser? Function() currentUser,
    required RoomRepository rooms,
    required Clock clock,
    required IdGenerator ids,
  })  : _currentUser = currentUser,
        _rooms = rooms,
        _clock = clock,
        _ids = ids;

  final AppUser? Function() _currentUser;
  final RoomRepository _rooms;
  final Clock _clock;
  final IdGenerator _ids;
  final _byRoom = <String, Map<String, RoomMessage>>{};
  final _changes = StreamController<void>.broadcast();

  @override
  String newId() => _ids.next();

  List<RoomMessage> _visible(String roomId, String uid) => [
        for (final m in (_byRoom[roomId]?.values.toList() ?? []).reversed)
          if (m.senderUid == uid || m.recipientUids.contains(uid)) m,
      ];

  @override
  Stream<List<RoomMessage>> watch(String roomId, String uid) =>
      Stream.multi((controller) {
        controller.add(_visible(roomId, uid));
        final sub = _changes.stream
            .listen((_) => controller.add(_visible(roomId, uid)));
        controller.onCancel = sub.cancel;
      });

  @override
  Future<void> send(
    String roomId, {
    required String id,
    required String text,
    required MessagePriority priority,
  }) async {
    final me = _currentUser();
    final members = await _rooms.watchMembers(roomId).first;
    if (me == null || !members.any((m) => m.uid == me.uid)) {
      throw RoomFailure(RoomErrorCode.permissionDenied);
    }
    final body = text.trim();
    if (body.isEmpty || body.length > maxMessageLength) {
      throw RoomFailure(RoomErrorCode.invalidArgument);
    }
    (_byRoom[roomId] ??= {}).putIfAbsent(
      id,
      () => RoomMessage(
        id: id,
        senderUid: me.uid,
        senderName: me.displayName,
        text: body,
        priority: priority,
        sentAt: _clock.now(),
        recipientUids: [
          for (final m in members)
            if (m.uid != me.uid) m.uid,
        ],
        readBy: const {},
      ),
    );
    _changes.add(null);
  }

  @override
  Future<void> markRead(String roomId, List<String> messageIds) async {
    final uid = _currentUser()?.uid;
    final messages = _byRoom[roomId];
    if (uid == null || messages == null) return;
    for (final id in messageIds) {
      final m = messages[id];
      if (m == null || !m.isUnreadBy(uid)) continue;
      messages[id] = RoomMessage(
        id: m.id,
        senderUid: m.senderUid,
        senderName: m.senderName,
        text: m.text,
        priority: m.priority,
        sentAt: m.sentAt,
        recipientUids: m.recipientUids,
        readBy: {...m.readBy, uid: _clock.now()},
      );
    }
    _changes.add(null);
  }
}
