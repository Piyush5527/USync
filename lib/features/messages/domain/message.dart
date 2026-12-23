import 'package:flutter/foundation.dart';

const maxMessageLength = 1000;

enum MessagePriority { normal, high }

@immutable
class RoomMessage {
  const RoomMessage({
    required this.id,
    required this.senderUid,
    required this.senderName,
    required this.text,
    required this.priority,
    required this.recipientUids,
    required this.readBy,
    this.sentAt,
  });

  final String id;
  final String senderUid;
  final String senderName;
  final String text;
  final MessagePriority priority;

  /// Null for the moment between sending and the server's timestamp.
  final DateTime? sentAt;

  /// Members at the time of sending, without the sender.
  final List<String> recipientUids;

  /// Read time per recipient.
  final Map<String, DateTime?> readBy;

  bool isUnreadBy(String uid) =>
      recipientUids.contains(uid) && !readBy.containsKey(uid);
}

/// Shared by all reminders of one message.
String messageKey(String roomId, String messageId) => 'msg:$roomId:$messageId';
