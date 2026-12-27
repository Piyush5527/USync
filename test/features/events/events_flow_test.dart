import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_app.dart';

/// The calendar is the first tab.
Future<void> openOccasions(WidgetTester tester) async {
  await tester.tap(find.text('Occasions'));
  await tester.pumpAndSettle();
}

Future<void> enterTitle(WidgetTester tester, String text) async {
  await tester.enterText(find.widgetWithText(TextField, 'Title'), text);
}

Future<void> save(WidgetTester tester) async {
  await tester.tap(find.byType(FilledButton).last);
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
    expect(find.text('Create occasion'), findsWidgets);

    await enterTitle(tester, 'Mom birthday');
    await save(tester);

    expect(find.text('Mom birthday'), findsOneWidget);
    expect(find.text('Occasion, all day'), findsOneWidget);
    expect(find.text('This week'), findsOneWidget);
    expect(find.text('No occasions yet'), findsNothing);
  });

  testWidgets('saving without a title shows an error and stays on the form',
      (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(buildTestApp());
    await signIn(tester);
    await openOccasions(tester);

    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    await save(tester);

    expect(find.text('Enter a title.'), findsOneWidget);
    expect(find.text('Create occasion'), findsWidgets);
  });

  testWidgets('a high-priority event shows its priority label', (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(buildTestApp());
    await signIn(tester);

    await tester.tap(find.text('Events & Tasks'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(find.text('Create event'), findsWidgets);

    await enterTitle(tester, 'Pay rent');
    await tester.scrollUntilVisible(
      find.text('High'),
      200,
      scrollable: find
          .descendant(
              of: find.byType(Dialog), matching: find.byType(Scrollable))
          .first,
    );
    // Clear of the button that stays at the bottom.
    await tester.ensureVisible(find.text('High'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('High'));
    await tester.pumpAndSettle();
    await tester.drag(
      find.descendant(of: find.byType(Dialog), matching: find.byType(ListView)),
      const Offset(0, -500),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('every 2 minutes'), findsOneWidget);
    await save(tester);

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
    await save(tester);

    await tester.tap(find.text('Anniversary'));
    await tester.pumpAndSettle();
    expect(find.text('Personal'), findsOneWidget);

    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
    expect(find.text('Edit occasion'), findsOneWidget);
    await enterTitle(tester, 'Wedding anniversary');
    await save(tester);
    expect(find.text('Wedding anniversary'), findsWidgets);

    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Event deleted'), findsOneWidget);
    expect(find.text('No occasions yet'), findsOneWidget);
  });
}
