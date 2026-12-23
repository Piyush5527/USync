import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:usync/shared/widgets/widgets.dart';

void main() {
  testWidgets('confirms only after being held', (tester) async {
    var confirmed = 0;
    await tester.pumpWidget(MaterialApp(
      home: Center(
        child: HoldButton(label: 'Hold', onConfirmed: () => confirmed++),
      ),
    ));
    final centre = tester.getCenter(find.byType(HoldButton));

    var press = await tester.startGesture(centre);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await press.up();
    await tester.pumpAndSettle();
    expect(confirmed, 0);

    press = await tester.startGesture(centre);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    await press.up();
    expect(confirmed, 1);
  });
}
