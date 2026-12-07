import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:usync/core/errors/failure.dart';
import 'package:usync/shared/widgets/widgets.dart';

Widget host(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  testWidgets('AppCard forwards taps', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
        host(AppCard(onTap: () => taps++, child: const Text('card'))));
    await tester.tap(find.text('card'));
    expect(taps, 1);
  });

  testWidgets('AppButton is disabled while loading', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
        host(AppButton(label: 'Go', isLoading: true, onPressed: () => taps++)));
    await tester.tap(find.byType(FilledButton));
    expect(taps, 0);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Go'), findsNothing);
  });

  testWidgets('AsyncValueView renders loading, error with retry, and data',
      (tester) async {
    var retries = 0;
    Widget view(AsyncValue<String> value) => host(AsyncValueView<String>(
          value: value,
          onRetry: () => retries++,
          data: (d) => Text('data:$d'),
        ));

    await tester.pumpWidget(view(const AsyncLoading()));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pumpWidget(
        view(const AsyncError(StorageFailure('disk full'), StackTrace.empty)));
    expect(find.text('disk full'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(retries, 1);

    await tester.pumpWidget(view(const AsyncData('ok')));
    expect(find.text('data:ok'), findsOneWidget);
  });

  testWidgets('ErrorState hides internal error text for unknown errors',
      (tester) async {
    await tester
        .pumpWidget(host(ErrorState(error: StateError('secret internals'))));
    expect(find.textContaining('secret internals'), findsNothing);
    expect(find.textContaining('Something went wrong'), findsWidgets);
  });

  testWidgets('EmptyState shows its action', (tester) async {
    var pressed = false;
    await tester.pumpWidget(host(EmptyState(
      icon: Icons.inbox,
      title: 'Empty',
      actionLabel: 'Add',
      onAction: () => pressed = true,
    )));
    await tester.tap(find.text('Add'));
    expect(pressed, isTrue);
  });
}
