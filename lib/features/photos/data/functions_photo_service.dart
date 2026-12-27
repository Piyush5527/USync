import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../../../core/logging/app_logger.dart';
import '../domain/photo_service.dart';

/// Reads the user's photo; changes go through `functions/`.
class FunctionsPhotoService implements PhotoService {
  const FunctionsPhotoService(this._db, this._functions, this._logger);

  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;
  final AppLogger _logger;

  @override
  Stream<String?> watchMyPhoto(String uid) => _db
      .collection('users')
      .doc(uid)
      .collection('profile')
      .doc('photo')
      .snapshots()
      .map((doc) => doc.data()?['photo'] as String?);

  @override
  Future<void> setMyPhoto(String? photo) =>
      _call('setProfilePhoto', {'photo': photo});

  @override
  Future<void> setRoomPhoto(String roomId, String? photo) =>
      _call('setRoomPhoto', {'roomId': roomId, 'photo': photo});

  Future<void> _call(String name, Map<String, Object?> data) async {
    try {
      await _functions.httpsCallable(name).call<Object?>(data);
    } on FirebaseFunctionsException catch (e) {
      _logger.error('photos.$name.failed:${e.code}', e);
      throw PhotoFailure(e.code == 'not-found'
          ? 'Changing photos is not available yet.'
          : 'Could not save the photo. Check your connection and try again.');
    }
  }
}
