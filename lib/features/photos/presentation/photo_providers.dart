import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../auth/presentation/auth_providers.dart';

/// The signed-in user's picture: their upload, else the sign-in one.
final myPhotoProvider = Provider.autoDispose<String?>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return null;
  return ref.watch(_uploadedPhotoProvider(user.uid)).valueOrNull ??
      user.photoUrl;
});

final _uploadedPhotoProvider =
    StreamProvider.autoDispose.family<String?, String>(
  (ref, uid) => ref.watch(photoServiceProvider).watchMyPhoto(uid),
);

/// Whether there is an uploaded picture to remove.
final hasUploadedPhotoProvider = Provider.autoDispose<bool>((ref) {
  final user = ref.watch(currentUserProvider);
  return user != null &&
      ref.watch(_uploadedPhotoProvider(user.uid)).valueOrNull != null;
});
