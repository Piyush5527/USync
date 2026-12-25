/// Invitation codes made on this phone, so the host can see them again. The
/// server only keeps a hash and cannot give a code back.
abstract interface class InviteCodeStore {
  String? codeFor(String inviteId);

  Future<void> save(String inviteId, String code, DateTime expiresAt);

  Future<void> remove(String inviteId);

  Future<void> clear();
}

class InMemoryInviteCodeStore implements InviteCodeStore {
  final _codes = <String, String>{};

  @override
  String? codeFor(String inviteId) => _codes[inviteId];

  @override
  Future<void> save(String inviteId, String code, DateTime expiresAt) async =>
      _codes[inviteId] = code;

  @override
  Future<void> remove(String inviteId) async => _codes.remove(inviteId);

  @override
  Future<void> clear() async => _codes.clear();
}
