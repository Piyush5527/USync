import 'dart:async';

import '../domain/auth_repository.dart';

/// Local stand-in until Firebase Auth is configured. Holds no credentials
/// and does not persist the session.
class DemoAuthRepository implements AuthRepository {
  static const demoUser = AppUser(
    uid: 'demo-user',
    displayName: 'Demo User',
    email: 'demo@usync.local',
  );

  final _changes = StreamController<AppUser?>.broadcast();
  AppUser? _user;

  @override
  bool get isDemo => true;

  @override
  AppUser? get currentUser => _user;

  @override
  Stream<AppUser?> authStateChanges() => Stream.multi((controller) {
        controller.add(_user);
        final sub = _changes.stream.listen(controller.add);
        controller.onCancel = sub.cancel;
      });

  @override
  Future<AppUser> signInWithGoogle() async {
    _user = demoUser;
    _changes.add(_user);
    return demoUser;
  }

  /// Passwords are ignored and never stored.
  @override
  Future<AppUser> signInWithEmail(String email, String password) =>
      signInWithGoogle();

  @override
  Future<AppUser> registerWithEmail({
    required String name,
    required String email,
    required String password,
  }) =>
      signInWithGoogle();

  @override
  Future<void> sendPasswordReset(String email) async {}

  @override
  Future<void> signOut() async {
    _user = null;
    _changes.add(null);
  }
}
