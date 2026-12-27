import 'dart:convert';

import 'package:flutter/material.dart';

/// Decoded once, so a rebuild does not reload the picture.
final _decoded = <String, MemoryImage>{};

/// The picture behind a web address or an uploaded data URL.
ImageProvider? photoImage(String? url) {
  if (url == null || url.isEmpty) return null;
  if (!url.startsWith('data:')) return NetworkImage(url);
  final known = _decoded[url];
  if (known != null) return known;
  try {
    if (_decoded.length >= 50) _decoded.clear();
    return _decoded[url] = MemoryImage(base64Decode(url.split(',').last));
  } on FormatException {
    return null;
  }
}

/// Photo when available, otherwise the person's initial.
class UserAvatar extends StatelessWidget {
  const UserAvatar(
      {super.key, required this.name, this.photoUrl, this.radius = 20});

  final String name;
  final String? photoUrl;
  final double radius;

  @override
  Widget build(BuildContext context) => CircleAvatar(
        radius: radius,
        foregroundImage: photoImage(photoUrl),
        child: Text(name.isEmpty ? '?' : name.characters.first.toUpperCase()),
      );
}

/// The room's photo, otherwise a group icon.
class RoomAvatar extends StatelessWidget {
  const RoomAvatar({super.key, this.photoUrl, this.radius = 20});

  final String? photoUrl;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final image = photoImage(photoUrl);
    return CircleAvatar(
      radius: radius,
      backgroundColor: scheme.primaryContainer,
      foregroundColor: scheme.onPrimaryContainer,
      foregroundImage: image,
      child: image == null ? Icon(Icons.groups, size: radius * 1.2) : null,
    );
  }
}

/// An avatar with a camera button on it.
class EditableAvatar extends StatelessWidget {
  const EditableAvatar({
    super.key,
    required this.avatar,
    required this.onEdit,
    this.label = 'Change photo',
  });

  final Widget avatar;
  final VoidCallback onEdit;
  final String label;

  @override
  Widget build(BuildContext context) => Stack(
        clipBehavior: Clip.none,
        children: [
          avatar,
          Positioned(
            right: -12,
            bottom: -12,
            child: IconButton.filled(
              tooltip: label,
              iconSize: 18,
              icon: const Icon(Icons.photo_camera),
              onPressed: onEdit,
            ),
          ),
        ],
      );
}
