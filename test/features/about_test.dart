import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:usync/app/providers.dart';
import 'package:usync/core/errors/failure.dart';
import 'package:usync/features/auth/domain/account_service.dart';

import '../helpers/test_app.dart';

class _Account implements AccountService {
  _Account({this.failure});

  final Failure? failure;
  var calls = 0;

  @override
  Future<void> deleteAccount() async {
    calls++;
    final error = failure;
    if (error != null) throw error;
  }
}

Future<_Account> _openAbout(WidgetTester tester, [_Account? account]) async {
  useTallScreen(tester);
  final service = account ?? _Account();
  await tester.pumpWidget(buildTestApp(
    overrides: [accountServiceProvider.overrideWithValue(service)],
  ));
  await signIn(tester);
  await tester.tap(find.text('Settings'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('About USync'));
  await tester.pumpAndSettle();
  return service;
}

void main() {
  testWidgets('cancelling keeps the account', (tester) async {
    final account = await _openAbout(tester);

    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(account.calls, 0);
    expect(find.text('Privacy policy'), findsOneWidget);
  });

  testWidgets('deleting signs out', (tester) async {
    final account = await _openAbout(tester);

    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(account.calls, 1);
    expect(find.byTooltip('Continue with Google'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 3));
  });

  testWidgets('a failed deletion keeps the user signed in', (tester) async {
    await _openAbout(
        tester, _Account(failure: const AuthFailure('No connection.')));

    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(find.text('No connection.'), findsOneWidget);
    expect(find.text('Privacy policy'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 3));
  });
}
