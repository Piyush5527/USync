abstract class Failure implements Exception {
  const Failure(this.message);

  final String message;

  @override
  String toString() => '$runtimeType';
}

final class StorageFailure extends Failure {
  const StorageFailure([super.message = 'Could not read or write local data.']);
}

final class AuthFailure extends Failure {
  const AuthFailure([super.message = 'Sign-in failed. Please try again.']);
}

final class PermissionDeniedFailure extends Failure {
  const PermissionDeniedFailure(
      [super.message = 'You do not have access to this item.']);
}

final class NotFoundFailure extends Failure {
  const NotFoundFailure([super.message = 'This item no longer exists.']);
}

String failureMessage(Object error) => error is Failure
    ? error.message
    : 'Something went wrong. Please try again.';
