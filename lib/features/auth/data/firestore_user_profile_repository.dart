import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/auth_repository.dart';
import '../domain/user_profile_repository.dart';

class FirestoreUserProfileRepository implements UserProfileRepository {
  const FirestoreUserProfileRepository(this._db);

  final FirebaseFirestore _db;

  @override
  Future<void> upsert(AppUser user) async {
    final ref = _db.collection('users').doc(user.uid);
    final existing = await ref.get();
    await ref.set({
      'displayName': user.displayName,
      'email': user.email,
      'photoUrl': user.photoUrl,
      'updatedAt': FieldValue.serverTimestamp(),
      if (!existing.exists) 'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }
}
