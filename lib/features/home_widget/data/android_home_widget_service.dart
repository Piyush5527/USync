import 'dart:async';

import 'package:flutter/services.dart';

import '../domain/home_widget_service.dart';

/// Talks to the widget providers through `MainActivity.kt`.
class AndroidHomeWidgetService implements HomeWidgetService {
  AndroidHomeWidgetService() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'actionArrived') _arrived.add(null);
    });
  }

  static const _channel = MethodChannel('usync/widget');

  final _arrived = StreamController<void>.broadcast();

  @override
  Future<void> update(String payload) =>
      _channel.invokeMethod<void>('update', payload);

  @override
  Future<void> clear() => _channel.invokeMethod<void>('clear');

  @override
  Future<WidgetAction?> takeAction() async {
    final action =
        await _channel.invokeMapMethod<String, Object?>('takeAction');
    if (action == null) return null;
    return WidgetAction(
      action['eventId']! as String,
      complete: action['complete']! as bool,
    );
  }

  @override
  Stream<void> get actionArrived => _arrived.stream;
}
