import 'package:flutter/material.dart';

/// Every hard-coded colour in the app. Change a value here to restyle it.
/// Widgets read colours from `Theme.of(context).colorScheme`, not from here.
abstract final class AppColors {
  /// The logo blue: the primary colour in light mode, and what Material
  /// generates the rest of both palettes from.
  static const brand = Color(0xFF2242B0);

  /// Priority and occasion accents on event tiles.
  static const high = Color(0xFFB25E00);
  static const veryHigh = Color(0xFFC62828);
  static const occasion = Color(0xFF8E3A9D);

  /// Screen background in light mode.
  static const lightBackground = Color(0xFFF7F8FD);
}
