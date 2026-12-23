import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/errors/failure.dart';
import '../../../core/logging/app_logger.dart';
import '../domain/auth_repository.dart';
import '../domain/user_profile_repository.dart';

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({
    required FirebaseAuth auth,
    required GoogleSignIn googleSignIn,
    required UserProfileRepository profiles,
    required AppLogger logger,
  })  : _auth = auth,
        _googleSignIn = googleSignIn,
        _profiles = profiles,
        _logger = logger;

  final FirebaseAuth _auth;
  final GoogleSignIn _googleSignIn;
  final UserProfileRepository _profiles;
  final AppLogger _logger;
  Future<void>? _googleInit;

  @override
  bool get isDemo => false;

  @override
  AppUser? get currentUser => _toUser(_auth.currentUser);

  @override
  // userChanges also reports the name being set just after registration.
  Stream<AppUser?> authStateChanges() => _auth.userChanges().map(_toUser);

  @override
  Future<AppUser> signInWithGoogle() async {
    try {
      await (_googleInit ??= _googleSignIn.initialize());
      final account = await _googleSignIn.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) throw const AuthFailure();

      final credential = await _auth.signInWithCredential(
        GoogleAuthProvider.credential(idToken: idToken),
      );
      final user = _toUser(credential.user);
      if (user == null) throw const AuthFailure();

      await _saveProfile(user);
      return user;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        throw const AuthFailure('Sign-in was cancelled.');
      }
      _logger.error('auth.google_sign_in_failed:${e.code.name}', e);
      throw const AuthFailure();
    } on FirebaseAuthException catch (e) {
      _logger.error('auth.firebase_sign_in_failed:${e.code}', e);
      throw const AuthFailure();
    }
  }

  @override
  Future<AppUser> signInWithEmail(String email, String password) =>
      _withEmail(() async {
        final credential = await _auth.signInWithEmailAndPassword(
            email: email, password: password);
        return credential.user;
      });

  @override
  Future<AppUser> registerWithEmail({
    required String name,
    required String email,
    required String password,
  }) =>
      _withEmail(() async {
        final credential = await _auth.createUserWithEmailAndPassword(
            email: email, password: password);
        await credential.user?.updateDisplayName(name);
        await credential.user?.reload();
        // The backend reads the name from the token, so issue a new one.
        await _auth.currentUser?.getIdToken(true);
        return _auth.currentUser;
      });

  @override
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      throw _emailFailure(e);
    }
  }

  Future<AppUser> _withEmail(Future<User?> Function() action) async {
    try {
      final user = _toUser(await action());
      if (user == null) throw const AuthFailure();
      await _saveProfile(user);
      return user;
    } on FirebaseAuthException catch (e) {
      throw _emailFailure(e);
    }
  }

  AuthFailure _emailFailure(FirebaseAuthException e) {
    _logger.error('auth.email_failed:${e.code}', e);
    return switch (e.code) {
      'invalid-credential' ||
      'wrong-password' ||
      'user-not-found' =>
        const AuthFailure('Wrong email or password.'),
      'email-already-in-use' => const AuthFailure(
          'This email already has an account. Sign in, or use Google.'),
      'weak-password' => const AuthFailure('Choose a stronger password.'),
      'invalid-email' => const AuthFailure('That email address is not valid.'),
      'too-many-requests' =>
        const AuthFailure('Too many attempts. Try again later.'),
      'network-request-failed' =>
        const AuthFailure('No connection. Check your internet.'),
      'operation-not-allowed' =>
        const AuthFailure('Email sign-in is not enabled yet.'),
      _ => const AuthFailure(),
    };
  }

  @override
  Future<void> signOut() async {
    await _auth.signOut();
    try {
      await _googleSignIn.signOut();
    } on Object catch (e) {
      _logger.error('auth.google_sign_out_failed', e);
    }
  }

  /// A profile write failure must not block sign-in; it is retried next time.
  Future<void> _saveProfile(AppUser user) async {
    try {
      await _profiles.upsert(user);
    } on Object catch (e) {
      _logger.error('auth.profile_upsert_failed', e);
    }
  }

  AppUser? _toUser(User? user) {
    if (user == null) return null;
    return AppUser(
      uid: user.uid,
      displayName: user.displayName ?? '',
      email: user.email ?? '',
      photoUrl: user.photoURL,
    );
  }
}
