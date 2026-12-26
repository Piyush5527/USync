import 'package:cloud_functions/cloud_functions.dart';

import '../../../core/errors/failure.dart';
import '../../../core/logging/app_logger.dart';
import '../domain/account_service.dart';

/// Calls `deleteAccount` in `functions/`.
class FunctionsAccountService implements AccountService {
  const FunctionsAccountService(this._functions, this._logger);

  final FirebaseFunctions _functions;
  final AppLogger _logger;

  @override
  Future<void> deleteAccount() async {
    try {
      await _functions
          .httpsCallable(
            'deleteAccount',
            options: HttpsCallableOptions(timeout: const Duration(minutes: 9)),
          )
          .call<Object?>();
    } on FirebaseFunctionsException catch (e) {
      _logger.error('account.delete_failed:${e.code}', e);
      throw AuthFailure(e.code == 'not-found'
          ? 'Deleting accounts is not available yet.'
          : 'Could not delete your account. Check your connection and try '
              'again.');
    }
  }
}
