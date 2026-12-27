import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:usync/app/providers.dart';
import 'package:usync/app/theme/app_skin.dart';
import 'package:usync/app/theme/app_theme.dart';
import 'package:usync/app/theme/theme_mode_store.dart';

import '../helpers/test_app.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance() + 0.05, y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

void main() {
  test('text stays readable in every theme, light and dark', () {
    for (final skin in AppSkin.values) {
      for (final brightness in Brightness.values) {
        final (:scheme, :background) = AppTheme.colorsFor(skin, brightness);
        final pairs = {
          'text on page': (scheme.onSurface, background),
          'faint text on page': (scheme.onSurfaceVariant, background),
          'faint text on card': (scheme.onSurfaceVariant, scheme.surface),
          'button text': (scheme.onPrimary, scheme.primary),
          'link on card': (scheme.primary, scheme.surface),
          'own message': (scheme.onPrimaryContainer, scheme.primaryContainer),
        };
        for (final pair in pairs.entries) {
          expect(
            _contrast(pair.value.$1, pair.value.$2),
            greaterThanOrEqualTo(4.5),
            reason: '${skin.label} ${brightness.name}: ${pair.key}',
          );
        }
      }
    }
  });

  testWidgets('a chosen theme applies at once and is remembered',
      (tester) async {
    useTallScreen(tester);
    final store = InMemoryThemeModeStore();
    final overrides = [themeModeStoreProvider.overrideWithValue(store)];
    await tester.pumpWidget(buildTestApp(overrides: overrides));
    await signIn(tester);
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Appearance'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Racing'));
    await tester.pumpAndSettle();

    expect(store.loadSkin(), AppSkin.racing);
    // Still open: switching must not reset the page.
    expect(find.text('Light or dark'), findsOneWidget);
    final theme = Theme.of(tester.element(find.text('Light or dark')));
    expect(theme.extension<SkinStyle>()!.icons, AppSkin.racing.icons);
  });
}
