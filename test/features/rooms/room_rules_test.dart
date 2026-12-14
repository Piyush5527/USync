import 'package:flutter_test/flutter_test.dart';
import 'package:usync/features/auth/domain/auth_repository.dart';
import 'package:usync/features/rooms/domain/room.dart';
import 'package:usync/features/rooms/domain/room_failure.dart';

import '../../helpers/fakes.dart';
import '../../helpers/rooms_harness.dart';

/// The in-memory service mirrors the backend rules. These tests pin down the
/// product rules; the Cloud Functions implement the same behavior but are not
/// covered by automated tests (see docs/DECISIONS.md, D17).
void main() {
  final alice = person('alice', 'Alice');
  final bob = person('bob', 'Bob');
  late RoomsHarness h;

  setUp(() => h = RoomsHarness(actor: alice));

  Future<(String roomId, String token)> roomWithInvite() async {
    final roomId = await h.service.createRoom('Home');
    final invite = await h.service.createInvite(roomId);
    return (roomId, invite.token);
  }

  Future<void> join(AppUser user, String token) =>
      h.as(user, () => h.service.joinRoom(token));

  test('creating a room makes the creator its host', () async {
    final id = await h.service.createRoom('  Home  ');

    final room = await h.service.watchRoom(id).first;
    expect(room!.name, 'Home');
    expect(room.hostUid, 'alice');
    expect(room.memberCount, 1);
    final mine = await h.service.watchMyRooms('alice').first;
    expect(mine.single.role, RoomRole.host);
  });

  test('blank or oversized names are rejected', () async {
    await expectRoomError(
        h.service.createRoom('   '), RoomErrorCode.invalidArgument);
    await expectRoomError(
        h.service.createRoom('x' * 61), RoomErrorCode.invalidArgument);
  });

  test('joining needs a valid token, and members only see names and photos',
      () async {
    final (roomId, token) = await roomWithInvite();
    await join(bob, token);

    final members = await h.service.watchMembers(roomId).first;
    expect(members.map((m) => m.displayName), ['Alice', 'Bob']);
    expect(members.first.isHost, isTrue);
    expect((await h.service.watchRoom(roomId).first)!.memberCount, 2);
  });

  test('garbage and tampered tokens are invalid', () async {
    final (_, token) = await roomWithInvite();
    await expectRoomError(h.as(bob, () => h.service.joinRoom('nonsense')),
        RoomErrorCode.inviteInvalid);
    await expectRoomError(h.as(bob, () => h.service.joinRoom('$token-x')),
        RoomErrorCode.inviteInvalid);
  });

  test('a room holds at most 6 members; the seventh is refused', () async {
    final (roomId, token) = await roomWithInvite();
    for (var i = 2; i <= 6; i++) {
      await join(person('u$i', 'User $i'), token);
    }
    expect(
        (await h.service.watchRoom(roomId).first)!.memberCount, maxRoomMembers);

    final preview = await h.as(bob, () => h.service.previewInvite(token));
    expect(preview.isFull, isTrue);
    await expectRoomError(join(bob, token), RoomErrorCode.roomFull);
  });

  test('a freed seat can be taken again', () async {
    final (roomId, token) = await roomWithInvite();
    for (var i = 2; i <= 6; i++) {
      await join(person('u$i', 'User $i'), token);
    }
    await h.service.removeMember(roomId, 'u6');
    await join(bob, token);
    expect((await h.service.watchRoom(roomId).first)!.memberCount, 6);
  });

  test('joining twice is refused', () async {
    final (_, token) = await roomWithInvite();
    await join(bob, token);
    await expectRoomError(join(bob, token), RoomErrorCode.alreadyMember);
  });

  test('one person can be in several rooms', () async {
    final (_, tokenA) = await roomWithInvite();
    final roomB = await h.service.createRoom('Work');
    final tokenB = (await h.service.createInvite(roomB)).token;
    await join(bob, tokenA);
    await join(bob, tokenB);

    final mine = await h.service.watchMyRooms('bob').first;
    expect(mine.map((r) => r.name), ['Home', 'Work']);
  });

  test('invitations expire after 7 days', () async {
    final (_, token) = await roomWithInvite();
    h.clock.value = testNow.add(const Duration(days: 8));
    await expectRoomError(join(bob, token), RoomErrorCode.inviteExpired);
  });

  test('a revoked invitation stops working, including previews', () async {
    final roomId = await h.service.createRoom('Home');
    final invite = await h.service.createInvite(roomId);
    await h.service.revokeInvite(roomId, invite.inviteId);

    await expectRoomError(join(bob, invite.token), RoomErrorCode.inviteRevoked);
    await expectRoomError(
        h.as(bob, () => h.service.previewInvite(invite.token)),
        RoomErrorCode.inviteRevoked);
  });

  test('only the host can invite, remove or hand over the room', () async {
    final (roomId, token) = await roomWithInvite();
    await join(bob, token);

    await expectRoomError(h.as(bob, () => h.service.createInvite(roomId)),
        RoomErrorCode.permissionDenied);
    await expectRoomError(
        h.as(bob, () => h.service.removeMember(roomId, 'alice')),
        RoomErrorCode.permissionDenied);
    await expectRoomError(
        h.as(bob, () => h.service.transferHost(roomId, 'bob')),
        RoomErrorCode.permissionDenied);
    expect(
        await h.as(bob, () => h.service.watchInvites(roomId).first), isEmpty);
  });

  test('the host cannot remove themself', () async {
    final roomId = await h.service.createRoom('Home');
    await expectRoomError(h.service.removeMember(roomId, 'alice'),
        RoomErrorCode.hostActionRequired);
  });

  test('a removed member loses access and needs a newer invitation', () async {
    final (roomId, oldToken) = await roomWithInvite();
    await join(bob, oldToken);
    await h.service.removeMember(roomId, 'bob');

    expect(await h.as(bob, () => h.service.watchRoom(roomId).first), isNull);
    expect(await h.service.watchMyRooms('bob').first, isEmpty);
    await expectRoomError(join(bob, oldToken), RoomErrorCode.inviteInvalid);

    h.clock.value = testNow.add(const Duration(minutes: 5));
    final fresh = await h.service.createInvite(roomId);
    await join(bob, fresh.token);
    expect((await h.service.watchRoom(roomId).first)!.memberCount, 2);
  });

  test('a member who left can rejoin with the same invitation', () async {
    final (roomId, token) = await roomWithInvite();
    await join(bob, token);
    await h.as(bob, () => h.service.leaveRoom(roomId));
    expect((await h.service.watchRoom(roomId).first)!.memberCount, 1);

    await join(bob, token);
    expect((await h.service.watchRoom(roomId).first)!.memberCount, 2);
  });

  test('the host must hand over hosting before leaving', () async {
    final (roomId, token) = await roomWithInvite();
    await join(bob, token);

    await expectRoomError(
        h.service.leaveRoom(roomId), RoomErrorCode.hostTransferRequired);

    await h.service.transferHost(roomId, 'bob');
    expect((await h.service.watchRoom(roomId).first)!.hostUid, 'bob');
    await h.service.leaveRoom(roomId);

    final members = await h.as(bob, () => h.service.watchMembers(roomId).first);
    expect(members.single.uid, 'bob');
    expect(members.single.isHost, isTrue);
  });

  test('the last member leaving closes the room', () async {
    final (roomId, token) = await roomWithInvite();
    await h.service.leaveRoom(roomId);

    expect(await h.service.watchMyRooms('alice').first, isEmpty);
    await expectRoomError(join(bob, token), RoomErrorCode.inviteInvalid);
  });
}
