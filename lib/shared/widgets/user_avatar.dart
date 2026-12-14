import 'package:flutter/material.dart';

/// Photo when available, otherwise the person's initial.
class UserAvatar extends StatelessWidget {
  const UserAvatar(
      {super.key, required this.name, this.photoUrl, this.radius = 20});

  final String name;
  final String? photoUrl;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final url = photoUrl;
    return CircleAvatar(
      radius: radius,
      foregroundImage: url == null || url.isEmpty ? null : NetworkImage(url),
      child: Text(name.isEmpty ? '?' : name.characters.first.toUpperCase()),
    );
  }
}
