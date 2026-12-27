import 'dart:convert';
import 'dart:typed_data';

import '../../../core/errors/failure.dart';

/// Photos are small pictures kept as data URLs. The server checks who may
/// change them.
abstract interface class PhotoService {
  /// The user's own uploaded photo, or null.
  Stream<String?> watchMyPhoto(String uid);

  /// Null removes it.
  Future<void> setMyPhoto(String? photo);

  /// Null removes it.
  Future<void> setRoomPhoto(String roomId, String? photo);
}

abstract interface class PhotoPicker {
  /// A picture shrunk for upload, or null if none was chosen.
  Future<Uint8List?> pick({required bool camera});
}

final class PhotoFailure extends Failure {
  const PhotoFailure(super.message);
}

/// The server's limit.
const maxPhotoLength = 200000;

String photoDataUrl(Uint8List bytes) {
  bool startsWith(List<int> magic) =>
      bytes.length > magic.length &&
      [for (var i = 0; i < magic.length; i++) bytes[i] == magic[i]]
          .every((same) => same);

  final type = startsWith(const [0xFF, 0xD8, 0xFF])
      ? 'jpeg'
      : startsWith(const [0x89, 0x50, 0x4E, 0x47])
          ? 'png'
          : null;
  if (type == null) throw const PhotoFailure('Choose a JPEG or PNG photo.');
  final url = 'data:image/$type;base64,${base64Encode(bytes)}';
  if (url.length > maxPhotoLength) {
    throw const PhotoFailure('This photo is too large. Choose another.');
  }
  return url;
}
