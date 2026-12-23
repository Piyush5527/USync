import 'dart:async';
import 'dart:ui';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/logging/app_logger.dart';
import '../../reminders/data/local_notification_scheduler.dart';
import '../domain/message_repository.dart';
import 'message_notifications.dart';

/// Who is signed in on this device, readable from the background isolate.
const _uidKey = 'push.uid';

Future<bool> _isForSignedInUser(RemoteMessage message) async =>
    await SharedPreferencesAsync().getString(_uidKey) ==
    message.data['recipientUid'];

/// Runs in a background isolate when a push arrives and the app is not open.
@pragma('vm:entry-point')
Future<void> onPushInBackground(RemoteMessage message) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  await Firebase.initializeApp();
  if (!await _isForSignedInUser(message)) return;
  final plugin = FlutterLocalNotificationsPlugin();
  await plugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('ic_stat_usync'),
    ),
    onDidReceiveBackgroundNotificationResponse: onReminderActionInBackground,
  );
  await handleMessagePush(plugin, message.data);
}

/// The device token is the document id under `users/{uid}/devices`.
class FcmPushService implements PushService {
  FcmPushService(this._messaging, this._db, this._logger);

  final FirebaseMessaging _messaging;
  final FirebaseFirestore _db;
  final AppLogger _logger;
  final _prefs = SharedPreferencesAsync();
  StreamSubscription<String>? _refresh;
  StreamSubscription<RemoteMessage>? _foreground;
  String? _uid;

  @override
  String? openRoomId;

  DocumentReference<Map<String, dynamic>> _device(String uid, String token) =>
      _db.collection('users').doc(uid).collection('devices').doc(token);

  Future<void> _save(String uid, String token) =>
      _device(uid, token).set({'updatedAt': FieldValue.serverTimestamp()});

  @override
  Future<void> register(String uid) async {
    if (_uid == uid) return;
    _uid = uid;
    await _prefs.setString(_uidKey, uid);
    await _refresh?.cancel();
    await _foreground?.cancel();
    _foreground = FirebaseMessaging.onMessage.listen((message) async {
      if (!await _isForSignedInUser(message)) return;
      await handleMessagePush(
        FlutterLocalNotificationsPlugin(),
        message.data,
        openRoomId: openRoomId,
      );
    });
    _refresh = _messaging.onTokenRefresh.listen((t) => _save(uid, t));
    final token = await _messaging.getToken();
    // Not awaited: offline writes are queued by Firestore.
    if (token != null) {
      unawaited(_save(uid, token)
          .catchError((Object e) => _logger.error('push.register_failed', e)));
    }
  }

  @override
  Future<void> unregister() async {
    final uid = _uid;
    _uid = null;
    await _refresh?.cancel();
    await _foreground?.cancel();
    await _prefs.remove(_uidKey);
    try {
      final token = await _messaging.getToken();
      if (uid != null && token != null) {
        await _device(uid, token).delete().timeout(const Duration(seconds: 5));
      }
      // Invalidates the token even if the delete did not get through.
      await _messaging.deleteToken();
    } on Object catch (e) {
      _logger.error('push.unregister_failed', e);
    }
  }
}
