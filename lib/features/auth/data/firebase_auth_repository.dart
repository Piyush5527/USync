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
  Stream<AppUser?> authStateChanges() => _auth.authStateChanges().map(_toUser);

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
