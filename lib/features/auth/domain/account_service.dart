abstract interface class AccountService {
  /// Removes the signed-in account and its data for good.
  Future<void> deleteAccount();
}
