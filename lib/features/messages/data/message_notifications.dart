import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../reminders/domain/reminder.dart';
import '../domain/message.dart';

/// Turns a data push into notifications. Text of the message is never shown.
///
/// A high message repeats every 2 minutes for up to 10 minutes; the repeats
/// are scheduled on this device and cancelled when the message is read.
Future<void> handleMessagePush(
  FlutterLocalNotificationsPlugin plugin,
  Map<String, dynamic> data, {
  String? openRoomId,
}) async {
  final roomId = data['roomId'] as String?;
  if (roomId == null) return;

  if (data['type'] == 'read') {
    for (final id in (data['messageIds'] as String? ?? '').split(',')) {
      for (var i = 0; i < attemptsWhenRepeating; i++) {
        await plugin.cancel(id: reminderId(messageKey(roomId, id), i));
      }
    }
    return;
  }

  final messageId = data['messageId'] as String?;
  if (data['type'] != 'message' || messageId == null) return;
  if (roomId == openRoomId) return;

  final key = messageKey(roomId, messageId);
  final high = data['priority'] == 'high';
  final title = high ? 'Important message' : 'New message';
  final body = 'From ${data['senderName'] ?? 'a room member'}';
  final android = plugin.resolvePlatformSpecificImplementation<
      AndroidFlutterLocalNotificationsPlugin>();
  final exact = await android?.canScheduleExactNotifications() ?? false;

  final attempts = high ? attemptsWhenRepeating : 1;
  for (var i = 0; i < attempts; i++) {
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        high ? 'messages_high' : 'messages',
        high ? 'High priority messages' : 'Messages',
        importance: high ? Importance.max : Importance.high,
        priority: high ? Priority.max : Priority.high,
        category: AndroidNotificationCategory.message,
        visibility: NotificationVisibility.private,
        timeoutAfter:
            high && i < attempts - 1 ? repeatEvery.inMilliseconds : null,
      ),
    );
    final id = reminderId(key, i);
    if (i == 0) {
      await plugin.show(
          id: id,
          title: title,
          body: body,
          notificationDetails: details,
          payload: key);
    } else {
      await plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        payload: key,
        scheduledDate:
            tz.TZDateTime.from(DateTime.now().add(repeatEvery * i), tz.UTC),
        androidScheduleMode: exact
            ? AndroidScheduleMode.alarmClock
            : AndroidScheduleMode.inexactAllowWhileIdle,
        notificationDetails: details,
      );
    }
  }
}
