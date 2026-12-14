import 'auth_repository.dart';

/// Stores the app-side profile (`users/{uid}`) after a successful sign-in.
abstract interface class UserProfileRepository {
  Future<void> upsert(AppUser user);
}
