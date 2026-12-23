import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:usync/app/app.dart';
import 'package:usync/app/providers.dart';
import 'package:usync/core/logging/app_logger.dart';
import 'package:usync/features/events/data/event_local_data_source.dart';

import 'fakes.dart';

Widget buildTestApp({
  EventLocalDataSource? source,
  List<Override> overrides = const [],
}) {
  return ProviderScope(
    overrides: [
      ...overrides,
      timeZoneServiceProvider.overrideWithValue(testZones()),
      clockProvider.overrideWithValue(FixedClock(testNow)),
      idGeneratorProvider.overrideWithValue(SequentialIdGenerator()),
      loggerProvider.overrideWithValue(const SilentAppLogger()),
      eventLocalDataSourceProvider
          .overrideWithValue(source ?? InMemoryEventLocalDataSource()),
    ],
    child: const UsyncApp(),
  );
}

/// Taller than the default test surface so forms fit without scrolling.
void useTallScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> signIn(WidgetTester tester) async {
  await tester.pumpAndSettle();
  final google = find.byTooltip('Continue with Google');
  await tester.ensureVisible(google);
  await tester.tap(google);
  await tester.pumpAndSettle();
}
