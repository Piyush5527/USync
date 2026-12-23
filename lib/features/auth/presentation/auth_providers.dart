import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/errors/failure.dart';
import '../domain/auth_repository.dart';

final authStateProvider = StreamProvider<AppUser?>(
  (ref) => ref.watch(authRepositoryProvider).authStateChanges(),
);

final currentUserProvider =
    Provider<AppUser?>((ref) => ref.watch(authStateProvider).valueOrNull);

final signInControllerProvider =
    AsyncNotifierProvider.autoDispose<SignInController, void>(
        SignInController.new);

class SignInController extends AutoDisposeAsyncNotifier<void> {
  @override
  Future<void> build() async {}

  Future<bool> signInWithGoogle() => _run((auth) => auth.signInWithGoogle());

  Future<bool> signInWithEmail(String email, String password) =>
      _run((auth) => auth.signInWithEmail(email, password));

  Future<bool> register(String name, String email, String password) =>
      _run((auth) =>
          auth.registerWithEmail(name: name, email: email, password: password));

  Future<bool> resetPassword(String email) =>
      _run((auth) => auth.sendPasswordReset(email));

  Future<bool> _run(Future<Object?> Function(AuthRepository) action) async {
    state = const AsyncLoading();
    final result = await AsyncValue.guard(() async {
      try {
        await action(ref.read(authRepositoryProvider));
      } on Failure {
        rethrow;
      } on Object {
        throw const AuthFailure();
      }
    });
    state = result;
    return !result.hasError;
  }
}
