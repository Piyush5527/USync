import 'dart:async';

import 'package:flutter/services.dart';

import '../../../core/time/calendar_date.dart';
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
    final eventId = action['eventId'] as String?;
    return eventId == null
        ? const WidgetAction.newTodo()
        : WidgetAction(
            eventId,
            complete: action['complete']! as bool,
            date: _date(action['date']),
          );
  }

  static CalendarDate? _date(Object? iso) =>
      iso == null ? null : CalendarDate.parse(iso as String);

  @override
  Future<List<WidgetTick>> pendingTicks() async => [
        for (final tick in await _channel
                .invokeListMethod<Map<Object?, Object?>>('pendingTicks') ??
            const <Map<Object?, Object?>>[])
          WidgetTick(
            tick['tickId']! as String,
            eventId: tick['eventId']! as String,
            date: _date(tick['date']),
            minutes: tick['minutes'] as int?,
            series: tick['series'] == true,
            key: tick['key'] as String?,
          ),
      ];

  @override
  Future<void> dropTicks(List<String> ids) =>
      _channel.invokeMethod<void>('dropTicks', ids);

  @override
  Stream<void> get actionArrived => _arrived.stream;
}
