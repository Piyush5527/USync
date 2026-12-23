import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../../../core/logging/app_logger.dart';
import '../../rooms/data/functions_room_actions.dart';
import '../domain/message.dart';
import '../domain/message_repository.dart';

/// Reads from Firestore, writes through Cloud Functions. Message text is never
/// logged.
class FirestoreMessageRepository implements MessageRepository {
  const FirestoreMessageRepository(this._db, this._functions, this._logger);

  static const _latest = 100;

  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;
  final AppLogger _logger;

  CollectionReference<Map<String, dynamic>> _messages(String roomId) =>
      _db.collection('rooms').doc(roomId).collection('messages');

  @override
  String newId() => _db.collection('ids').doc().id;

  @override
  Stream<List<RoomMessage>> watch(String roomId, String uid) =>
      _messages(roomId)
          .where('participantUids', arrayContains: uid)
          .orderBy('createdAt', descending: true)
          .limit(_latest)
          .snapshots()
          .map((snap) => [for (final doc in snap.docs) _decode(doc)]);

  RoomMessage _decode(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    final readBy = (data['readBy'] as Map?) ?? const {};
    return RoomMessage(
      id: doc.id,
      senderUid: data['senderUid'] as String,
      senderName: data['senderName'] as String? ?? 'Member',
      text: data['text'] as String,
      priority: data['priority'] == 'high'
          ? MessagePriority.high
          : MessagePriority.normal,
      sentAt: (data['createdAt'] as Timestamp?)?.toDate(),
      recipientUids: List<String>.from(data['recipientUids'] as List),
      readBy: {
        for (final entry in readBy.entries)
          entry.key as String: (entry.value as Timestamp?)?.toDate(),
      },
    );
  }

  @override
  Future<void> send(
    String roomId, {
    required String id,
    required String text,
    required MessagePriority priority,
  }) =>
      _call('sendRoomMessage', {
        'roomId': roomId,
        'clientMessageId': id,
        'text': text,
        'priority': priority.name,
      });

  @override
  Future<void> markRead(String roomId, List<String> messageIds) =>
      _call('markMessagesRead', {'roomId': roomId, 'messageIds': messageIds});

  Future<void> _call(String name, Map<String, Object?> data) async {
    try {
      await _functions.httpsCallable(name).call<Object?>(data);
    } on FirebaseFunctionsException catch (e) {
      _logger.error('messages.$name.failed:${e.code}', e);
      throw roomFailureFrom(e);
    }
  }
}
