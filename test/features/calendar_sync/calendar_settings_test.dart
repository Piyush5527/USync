import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_app.dart';

void main() {
  testWidgets('connect a calendar, see it synced, then disconnect',
      (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(buildTestApp());
    await signIn(tester);
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Google Calendar'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Connect Google Calendar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Demo calendar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Last synced'), findsOneWidget);

    await tester.tap(find.text('Disconnect'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Disconnect'));
    await tester.pumpAndSettle();
    expect(find.text('Connect Google Calendar'), findsOneWidget);
  });
}
