import 'package:flutter/services.dart';

import '../domain/home_widget_service.dart';

/// Hands the data to `CalendarWidgetProvider.kt`.
class AndroidHomeWidgetService implements HomeWidgetService {
  const AndroidHomeWidgetService();

  static const _channel = MethodChannel('usync/widget');

  @override
  Future<void> update(String payload) =>
      _channel.invokeMethod<void>('update', payload);

  @override
  Future<void> clear() => _channel.invokeMethod<void>('clear');
}
