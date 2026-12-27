import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

    expect(find.text('Nothing on this day.'), findsOneWidget);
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
    await tester.tap(find.text('My profile'));
    await tester.pumpAndSettle();
    expect(find.text('Demo User'), findsOneWidget);

    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Sign out'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Continue with Google'), findsOneWidget);
    expect(find.text('Settings'), findsNothing);
  });
  testWidgets('back asks once before leaving the app', (tester) async {
    var exits = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemNavigator.pop') exits++;
        return null;
      },
    );
    await tester.pumpWidget(buildTestApp());
    await signIn(tester);

    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('Press back again to exit'), findsOneWidget);
    expect(exits, 0);

    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(exits, 1);
    await tester.pumpAndSettle(const Duration(seconds: 3));
  });
}
