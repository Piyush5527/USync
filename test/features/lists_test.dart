import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:usync/features/lists/data/in_memory_todo_repository.dart';
import 'package:usync/features/lists/domain/todo.dart';
import 'package:usync/features/lists/domain/todo_repository.dart';

import '../helpers/fakes.dart';
import '../helpers/rooms_harness.dart';
import '../helpers/test_app.dart';

void main() {
  test('who may see and change a shared list', () async {
    final h = RoomsHarness();
    final bob = person('bob', 'Bob');
    final roomId = await h.service.createRoom('Home');
    final token = (await h.service.createInvite(roomId)).token;
    await h.as(bob, () => h.service.joinRoom(token));

    var me = h.actor;
    final lists = InMemoryTodoRepository(
      currentUser: () => me,
      rooms: h.service,
    );
    final owner = me;
    var list = TodoList(
      id: 'l1',
      title: 'Groceries',
      ownerUid: owner.uid,
      ownerName: owner.displayName,
      createdAt: testNow,
      updatedAt: testNow,
    );
    TodoItem item(String id, String by) => TodoItem(
          id: id,
          text: 'Milk',
          done: false,
          createdBy: by,
          createdAt: testNow,
          updatedAt: testNow,
        );
    await lists.saveList(list);

    // Private: nobody else gets it.
    me = bob;
    await expectLater(
        lists.saveItem('l1', item('a', 'bob')), throwsA(isA<ListFailure>()));
    await expectLater(lists.saveList(list), throwsA(isA<ListFailure>()));

    me = owner;
    list = list.shared(
        roomId: roomId,
        defaultAccess: ListAccess.view,
        access: const {},
        at: testNow);
    await lists.saveList(list);
    expect(await lists.watchShared(roomId).first, hasLength(1));
    me = bob;
    await expectLater(
        lists.saveItem('l1', item('a', 'bob')), throwsA(isA<ListFailure>()));

    me = owner;
    await lists.saveList(list.shared(
        roomId: roomId,
        defaultAccess: ListAccess.view,
        access: const {'bob': ListAccess.edit},
        at: testNow));
    me = bob;
    await lists.saveItem('l1', item('a', 'bob'));
    expect(await lists.watchItems('l1').first, hasLength(1));
    await expectLater(lists.deleteList('l1'), throwsA(isA<ListFailure>()));
  });

  testWidgets('create a list, add an item and tick it', (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(buildTestApp());
    await signIn(tester);
    await tester.tap(find.text('Lists'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('New list'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.widgetWithText(TextField, 'List name'), 'Groceries');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Milk');
    await tester.tap(find.byTooltip('Add'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(CheckboxListTile, 'Milk'), findsOneWidget);

    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
  });
}
