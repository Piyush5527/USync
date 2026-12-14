import 'package:flutter/foundation.dart';

@immutable
class AppUser {
  const AppUser({
    required this.uid,
    required this.displayName,
    required this.email,
    this.photoUrl,
  });

  final String uid;
  final String displayName;
  final String email;
  final String? photoUrl;
}

abstract interface class AuthRepository {
  /// True while sign-in is a local stand-in rather than real Google sign-in.
  bool get isDemo;

  AppUser? get currentUser;

  /// Emits the current user immediately, then on every change.
  Stream<AppUser?> authStateChanges();

  Future<AppUser> signInWithGoogle();

  Future<void> signOut();
}
