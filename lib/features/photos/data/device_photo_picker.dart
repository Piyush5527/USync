import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../domain/photo_service.dart';

/// The system photo picker or camera app, so no permission is asked for.
class DevicePhotoPicker implements PhotoPicker {
  const DevicePhotoPicker();

  static const _side = 256.0;

  @override
  Future<Uint8List?> pick({required bool camera}) async {
    try {
      final file = await ImagePicker().pickImage(
        source: camera ? ImageSource.camera : ImageSource.gallery,
        maxWidth: _side,
        maxHeight: _side,
        imageQuality: 75,
        requestFullMetadata: false,
      );
      return await file?.readAsBytes();
    } on PlatformException {
      throw PhotoFailure(camera
          ? 'Could not open the camera.'
          : 'Could not open your photos.');
    }
  }
}
