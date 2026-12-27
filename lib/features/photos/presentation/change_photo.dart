import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/errors/failure.dart';
import '../../../shared/widgets/widgets.dart';
import '../domain/photo_service.dart';

enum _Choice { camera, gallery, remove }

/// Asks for a new picture, or to remove the current one, and saves it.
Future<void> changePhoto(
  BuildContext context,
  WidgetRef ref, {
  required bool canRemove,
  required Future<void> Function(PhotoService photos, String? photo) save,
}) async {
  final choice = await showModalBottomSheet<_Choice>(
    context: context,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (choice, icon, label) in [
            (_Choice.camera, Icons.photo_camera_outlined, 'Take a photo'),
            (_Choice.gallery, Icons.photo_outlined, 'Choose from gallery'),
            if (canRemove)
              (_Choice.remove, Icons.delete_outline, 'Remove photo'),
          ])
            ListTile(
              leading: Icon(icon),
              title: Text(label),
              onTap: () => Navigator.of(sheet).pop(choice),
            ),
        ],
      ),
    ),
  );
  if (choice == null || !context.mounted) return;

  final toast = AppToast.of(context);
  final picker = ref.read(photoPickerProvider);
  final photos = ref.read(photoServiceProvider);
  try {
    String? photo;
    if (choice != _Choice.remove) {
      final bytes = await picker.pick(camera: choice == _Choice.camera);
      if (bytes == null) return;
      photo = photoDataUrl(bytes);
    }
    toast.show(photo == null ? 'Removing…' : 'Uploading…');
    await save(photos, photo);
    toast.show(photo == null ? 'Photo removed' : 'Photo updated');
  } on Object catch (e) {
    toast.show(failureMessage(e));
  }
}
