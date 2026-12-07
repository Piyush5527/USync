import 'package:flutter/foundation.dart';

/// Logs event names and error types only. Never pass user content
/// (titles, descriptions, messages, tokens) to a logger.
abstract interface class AppLogger {
  void info(String event);
  void error(String event, Object error, [StackTrace? stackTrace]);
}

class DebugAppLogger implements AppLogger {
  const DebugAppLogger();

  @override
  void info(String event) => debugPrint('[usync] $event');

  @override
  void error(String event, Object error, [StackTrace? stackTrace]) =>
      debugPrint('[usync] $event (${error.runtimeType})');
}

class SilentAppLogger implements AppLogger {
  const SilentAppLogger();

  @override
  void info(String event) {}

  @override
  void error(String event, Object error, [StackTrace? stackTrace]) {}
}
