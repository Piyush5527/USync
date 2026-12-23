import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/test_app.dart';

void main() {
  testWidgets('signed-out users land on the welcome screen', (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(buildTestApp());
    await tester.pumpAndSettle();

    expect(find.byTooltip('Continue with Google'), findsOneWidget);
    expect(find.textContaining('does not give USync access'), findsOneWidget);
    expect(find.textContaining('Demo mode'), findsOneWidget);
    expect(find.text('Events'), findsNothing);
  });

  testWidgets('sign in shows empty states for both tabs', (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(buildTestApp());
    await signIn(tester);

    expect(find.text('No occasions yet'), findsOneWidget);
    await tester.tap(find.text('Events & Tasks'));
    await tester.pumpAndSettle();
    expect(find.text('Nothing scheduled'), findsOneWidget);
  });

  testWidgets('sign out returns to welcome and blocks the app', (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(buildTestApp());
    await signIn(tester);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();
    expect(find.text('Demo User'), findsOneWidget);

    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Sign out'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Continue with Google'), findsOneWidget);
    expect(find.text('Settings'), findsNothing);
  });
}
