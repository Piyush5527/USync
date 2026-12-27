import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:usync/features/messages/data/in_memory_message_repository.dart';
import 'package:usync/features/messages/domain/message.dart';

import '../helpers/fakes.dart';
import '../helpers/rooms_harness.dart';
import '../helpers/test_app.dart';

void main() {
  test('receipts are per recipient, and later joiners see nothing old',
      () async {
    final h = RoomsHarness();
    final bob = person('bob', 'Bob');
    final cara = person('cara', 'Cara');
    final roomId = await h.service.createRoom('Home');
    final token = (await h.service.createInvite(roomId)).token;
    await h.as(bob, () => h.service.joinRoom(token));

    var me = 'demo-user';
    final messages = InMemoryMessageRepository(
      currentUser: () => me == 'bob' ? bob : person('demo-user', 'Demo User'),
      rooms: h.service,
      clock: FixedClock(testNow),
      ids: SequentialIdGenerator(),
    );
    await messages.send(roomId,
        id: 'm1', text: 'Hi', priority: MessagePriority.high);
    await messages.send(roomId,
        id: 'm1', text: 'Hi', priority: MessagePriority.high);

    var seen = await messages.watch(roomId, 'demo-user').first;
    expect(seen, hasLength(1));
    expect(seen.single.recipientUids, ['bob']);
    expect(seen.single.readBy, isEmpty);

    me = 'bob';
    await messages.markRead(roomId, ['m1']);
    seen = await messages.watch(roomId, 'demo-user').first;
    expect(seen.single.readBy.keys, ['bob']);

    await h.as(cara, () => h.service.joinRoom(token));
    expect(await messages.watch(roomId, 'cara').first, isEmpty);
  });

  testWidgets('sending a message from the room shows it in the chat',
      (tester) async {
    useTallScreen(tester);
    final h = RoomsHarness();
    await h.service.createRoom('Home');
    await tester.pumpWidget(buildTestApp(overrides: h.overrides));
    await signIn(tester);

    await tester.tap(find.text('Rooms'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('No messages yet'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Dinner at 8');
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();
    // The demo store finishes only when real time is allowed to pass.
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(find.text('No messages yet'), findsNothing);
    expect(find.widgetWithText(TextField, 'Dinner at 8'), findsNothing);
    expect(find.textContaining('Dinner at 8'), findsOneWidget);
  });
}
