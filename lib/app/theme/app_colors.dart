import 'package:flutter/material.dart';

/// Every hard-coded colour in the app. Change a value here to restyle it.
/// Widgets read colours from `Theme.of(context).colorScheme`, not from here.
abstract final class AppColors {
  /// The brand colour. Material generates the light and dark palettes
  /// (primary, secondary, surfaces) from it.
  static const seed = Color(0xFFC4604A);

  /// Screen background in light mode.
  static const lightBackground = Color(0xFFFFF8F5);
}
