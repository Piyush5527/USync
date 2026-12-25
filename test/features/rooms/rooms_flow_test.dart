import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/rooms_harness.dart';
import '../../helpers/test_app.dart';

Future<void> openRoomsTab(WidgetTester tester) async {
  await tester.tap(find.text('Rooms'));
  await tester.pumpAndSettle();
}

Future<void> openRoomInfo(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Room info'));
  await tester.pumpAndSettle();
}

/// A room opens on its chat; members and codes are one tap further.
Future<void> openRoom(WidgetTester tester, String name) async {
  await tester.tap(find.text(name));
  await tester.pumpAndSettle();
  await openRoomInfo(tester);
}

/// Create and join sit behind the three dots.
Future<void> openRoomMenu(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Room options'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('empty rooms tab offers create and join', (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(buildTestApp(overrides: RoomsHarness().overrides));
    await signIn(tester);
    await openRoomsTab(tester);

    expect(find.text('No rooms yet'), findsOneWidget);
    expect(find.text('Create room'), findsNothing);
    await openRoomMenu(tester);
    expect(find.text('Create room'), findsOneWidget);
    expect(find.text('Join with code'), findsOneWidget);
  });

  testWidgets('creating a room shows the creator as host', (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(buildTestApp(overrides: RoomsHarness().overrides));
    await signIn(tester);
    await openRoomsTab(tester);

    await openRoomMenu(tester);
    await tester.tap(find.text('Create room'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Room name'), 'Home');
    await tester.tap(find.widgetWithText(FilledButton, 'Create'));
    await tester.pumpAndSettle();

    expect(find.text('No messages yet'), findsOneWidget);
    await openRoomInfo(tester);
    expect(find.text('Home'), findsWidgets);
    expect(find.text('1 of 6 members'), findsOneWidget);
    expect(find.text('Demo User (you)'), findsOneWidget);
    expect(find.text('Host'), findsOneWidget);
  });

  testWidgets('a blank room name shows an error', (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(buildTestApp(overrides: RoomsHarness().overrides));
    await signIn(tester);
    await openRoomsTab(tester);

    await openRoomMenu(tester);
    await tester.tap(find.text('Create room'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Create'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a room name.'), findsOneWidget);
  });

  testWidgets('host creates an invitation code once, then can cancel it',
      (tester) async {
    useTallScreen(tester);
    final h = RoomsHarness();
    await h.service.createRoom('Home');
    await tester.pumpWidget(buildTestApp(overrides: h.overrides));
    await signIn(tester);
    await openRoomsTab(tester);

    await openRoom(tester, 'Home');
    await tester.tap(find.byTooltip('Invite'));
    await tester.pumpAndSettle();

    expect(find.text('Invitation code'), findsOneWidget);
    final code =
        tester.widget<SelectableText>(find.byType(SelectableText)).data!;
    await tester.tap(find.widgetWithText(FilledButton, 'Done'));
    await tester.pumpAndSettle();

    expect(find.textContaining('used 0 times'), findsOneWidget);

    // The same phone can show it again.
    await tester.tap(find.text(code));
    await tester.pumpAndSettle();
    expect(find.byType(SelectableText), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Done'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.textContaining('used 0 times'), findsNothing);
  });

  testWidgets('joining with a valid code previews the room and joins it',
      (tester) async {
    useTallScreen(tester);
    final h = RoomsHarness();
    final host = person('host', 'Hannah');
    final token = await h.as(host, () async {
      final id = await h.service.createRoom('Family');
      return (await h.service.createInvite(id)).token;
    });
    await tester.pumpWidget(buildTestApp(overrides: h.overrides));
    await signIn(tester);
    await openRoomsTab(tester);

    await openRoomMenu(tester);
    await tester.tap(find.text('Join with code'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.widgetWithText(TextField, 'Invitation code'), token);
    await tester.tap(find.text('Check code'));
    await tester.pumpAndSettle();

    expect(find.text('Family'), findsOneWidget);
    expect(find.text('Hosted by Hannah'), findsOneWidget);
    expect(find.text('1 of 6 members'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Check code'), findsNothing);

    await tester.tap(find.widgetWithText(FilledButton, 'Join room'));
    await tester.pumpAndSettle();
    await openRoomInfo(tester);

    expect(find.text('2 of 6 members'), findsOneWidget);
    expect(find.text('Demo User (you)'), findsOneWidget);
    // A member cannot see host-only controls.
    expect(find.byTooltip('Invite'), findsNothing);
  });

  testWidgets('an invalid code shows an error and no preview', (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(buildTestApp(overrides: RoomsHarness().overrides));
    await signIn(tester);
    await openRoomsTab(tester);

    await openRoomMenu(tester);
    await tester.tap(find.text('Join with code'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.widgetWithText(TextField, 'Invitation code'), 'not-a-code');
    await tester.tap(find.text('Check code'));
    await tester.pumpAndSettle();

    expect(find.text('This invitation code is not valid.'), findsOneWidget);
    expect(find.text('Join room'), findsNothing);
  });

  testWidgets('host can remove a member', (tester) async {
    useTallScreen(tester);
    final h = RoomsHarness();
    final bob = person('bob', 'Bob');
    final roomId = await h.service.createRoom('Home');
    final token = (await h.service.createInvite(roomId)).token;
    await h.as(bob, () => h.service.joinRoom(token));

    await tester.pumpWidget(buildTestApp(overrides: h.overrides));
    await signIn(tester);
    await openRoomsTab(tester);
    await openRoom(tester, 'Home');
    expect(find.text('2 of 6 members'), findsOneWidget);

    await tester.tap(find.byTooltip('Manage Bob'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove from room'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Remove'));
    await tester.pumpAndSettle();

    expect(find.text('1 of 6 members'), findsOneWidget);
    expect(find.text('Bob'), findsNothing);
  });

  testWidgets('a host with other members is told to hand over before leaving',
      (tester) async {
    useTallScreen(tester);
    final h = RoomsHarness();
    final roomId = await h.service.createRoom('Home');
    final token = (await h.service.createInvite(roomId)).token;
    await h.as(person('bob', 'Bob'), () => h.service.joinRoom(token));

    await tester.pumpWidget(buildTestApp(overrides: h.overrides));
    await signIn(tester);
    await openRoomsTab(tester);
    await openRoom(tester, 'Home');

    await tester.tap(find.text('Leave room'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Leave'));
    await tester.pumpAndSettle();

    expect(find.text('Choose a new host before leaving the room.'),
        findsOneWidget);
    expect(find.text('2 of 6 members'), findsOneWidget);
  });

  testWidgets('a sole member can leave, which closes the room', (tester) async {
    useTallScreen(tester);
    final h = RoomsHarness();
    await h.service.createRoom('Home');

    await tester.pumpWidget(buildTestApp(overrides: h.overrides));
    await signIn(tester);
    await openRoomsTab(tester);
    await openRoom(tester, 'Home');

    await tester.tap(find.text('Leave room'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Leave'));
    await tester.pumpAndSettle();

    expect(find.text('No rooms yet'), findsOneWidget);
  });
}
