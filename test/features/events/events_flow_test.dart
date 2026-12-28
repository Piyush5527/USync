import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_app.dart';

/// The calendar is the first tab.
Future<void> openOccasions(WidgetTester tester) async {
  await tester.tap(find.text('Occasions'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('creating an occasion lists it with a date tile', (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(buildTestApp());
    await signIn(tester);
    await openOccasions(tester);

    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(find.text('New occasion'), findsWidgets);

    await enterTitle(tester, 'Mom birthday');
    await saveSheet(tester);

    expect(find.text('Mom birthday'), findsOneWidget);
    expect(find.text('Occasion, all day'), findsOneWidget);
    expect(find.text('This week'), findsOneWidget);
    expect(find.text('No occasions yet'), findsNothing);
  });

  testWidgets('nothing can be saved without a title', (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(buildTestApp());
    await signIn(tester);

    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    final save =
        tester.widget<TextButton>(find.widgetWithText(TextButton, 'Save').last);
    expect(save.onPressed, isNull);
  });

  testWidgets('a high-priority event shows its priority label', (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(buildTestApp());
    await signIn(tester);

    await tester.tap(find.text('Events & Tasks'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(find.text('New to-do'), findsWidgets);
    await enterTitle(tester, 'Pay rent');

    await tester.tap(find.text('Notify me'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('High'));
    await tester.pumpAndSettle();
    expect(find.textContaining('every 2 minutes'), findsOneWidget);
    await saveSheet(tester);
    await saveSheet(tester);

    expect(find.text('Pay rent'), findsOneWidget);
    expect(find.text('High'), findsOneWidget);
    expect(find.text('This week'), findsOneWidget);
  });

  testWidgets('event can be edited and then deleted', (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(buildTestApp());
    await signIn(tester);
    await openOccasions(tester);

    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    await enterTitle(tester, 'Anniversary');
    await saveSheet(tester);

    await tester.tap(find.text('Anniversary'));
    await tester.pumpAndSettle();
    expect(find.text('Personal'), findsOneWidget);

    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
    expect(find.text('Edit occasion'), findsOneWidget);
    await enterTitle(tester, 'Wedding anniversary');
    await saveSheet(tester);
    expect(find.text('Wedding anniversary'), findsWidgets);

    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Event deleted'), findsOneWidget);
    expect(find.text('No occasions yet'), findsOneWidget);
  });
}
