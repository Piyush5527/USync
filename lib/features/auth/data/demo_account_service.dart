import '../domain/account_service.dart';

/// Demo mode has no server account to remove.
class DemoAccountService implements AccountService {
  @override
  Future<void> deleteAccount() async {}
}
