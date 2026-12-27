import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:usync/app/providers.dart';
import 'package:usync/features/photos/domain/photo_service.dart';
import 'package:usync/shared/widgets/widgets.dart';

import '../helpers/rooms_harness.dart';
import '../helpers/test_app.dart';

/// A one pixel PNG.
final _png = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 0x0D, 0x49, 0x48, //
  0x44, 0x52, 0, 0, 0, 1, 0, 0, 0, 1, 8, 6, 0, 0, 0, 0x1F, 0x15, 0xC4, 0x89,
  0, 0, 0, 0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0, 1, 0, 0, 5, 0,
  1, 0x0D, 0x0A, 0x2D, 0xB4, 0, 0, 0, 0, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42,
  0x60, 0x82,
]);

class _Picker implements PhotoPicker {
  @override
  Future<Uint8List?> pick({required bool camera}) async => _png;
}

void main() {
  test('only small JPEG or PNG pictures are accepted', () {
    expect(photoDataUrl(_png), startsWith('data:image/png;base64,'));
    expect(() => photoDataUrl(Uint8List.fromList(const [1, 2, 3, 4, 5])),
        throwsA(isA<PhotoFailure>()));
    final huge = Uint8List(200000)..setAll(0, const [0xFF, 0xD8, 0xFF]);
    expect(() => photoDataUrl(huge), throwsA(isA<PhotoFailure>()));
  });

  testWidgets('a profile photo can be uploaded and removed', (tester) async {
    useTallScreen(tester);
    final h = RoomsHarness();
    await tester.pumpWidget(buildTestApp(overrides: [
      ...h.overrides,
      photoPickerProvider.overrideWithValue(_Picker()),
    ]));
    await signIn(tester);
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('My profile'));
    await tester.pumpAndSettle();

    Future<void> choose(String option) async {
      await tester.tap(find.byTooltip('Change photo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(option));
      await tester.pumpAndSettle();
      await tester.pumpAndSettle(const Duration(seconds: 3));
    }

    ImageProvider? shown() => tester
        .widget<CircleAvatar>(find.descendant(
            of: find.byType(EditableAvatar),
            matching: find.byType(CircleAvatar)))
        .foregroundImage;

    await choose('Choose from gallery');
    expect(shown(), isA<MemoryImage>());

    await choose('Remove photo');
    expect(shown(), isNull);
  });
}
