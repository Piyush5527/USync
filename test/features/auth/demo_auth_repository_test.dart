import 'package:flutter_test/flutter_test.dart';
import 'package:usync/features/auth/data/demo_auth_repository.dart';

void main() {
  test('emits signed-out, then the user, then signed-out again', () async {
    final repo = DemoAuthRepository();
    final states = <String?>[];
    final sub = repo.authStateChanges().listen((u) => states.add(u?.uid));

    await pumpEventQueue();
    await repo.signInWithGoogle();
    await pumpEventQueue();
    await repo.signOut();
    await pumpEventQueue();
    await sub.cancel();

    expect(states, [null, DemoAuthRepository.demoUser.uid, null]);
  });

  test('a late listener sees the current user immediately', () async {
    final repo = DemoAuthRepository();
    await repo.signInWithGoogle();
    expect((await repo.authStateChanges().first)?.uid, 'demo-user');
  });

  test('is flagged as demo', () => expect(DemoAuthRepository().isDemo, isTrue));
}
