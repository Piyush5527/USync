import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_app.dart';

void main() {
  testWidgets('email form validates before signing in', (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(buildTestApp());
    await tester.pumpAndSettle();

    final submit = find.widgetWithText(FilledButton, 'Sign in');
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Enter your email.'), findsOneWidget);
    expect(find.text('Use at least 6 characters.'), findsOneWidget);

    await tester.enterText(
        find.widgetWithText(TextFormField, 'Email'), 'a@example.com');
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Password'), 'test-pass');
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(submit, findsNothing);
  });

  testWidgets('creating an account asks for a name', (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(buildTestApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('New here? Create an account'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your name.'), findsOneWidget);
  });
}
