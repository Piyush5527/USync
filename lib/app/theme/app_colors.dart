import 'package:flutter/material.dart';

/// Colour tokens of the "USync design system" (project/tokens.json). Every
/// hard-coded colour in the app is here. Widgets read them from
/// `Theme.of(context)`, not from this file.
abstract final class AppColors {
  /// The launcher icon's colours, for the opening animation in every theme.
  static const brand = Color(0xFF0B5B70);
  static const onBrand = Color(0xFFFFFFFF);
  static const brandDot = Color(0xFF86CBDD);

  static const lightBackground = Color(0xFFF4F7F8);
  static const darkBackground = Color(0xFF0F1416);

  static const light = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF0B5B70),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFD9EBF0),
    onPrimaryContainer: Color(0xFF083F4E),
    secondary: Color(0xFF0B5B70),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFFD9EBF0),
    onSecondaryContainer: Color(0xFF083F4E),
    error: Color(0xFFA81E18),
    onError: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    onSurface: Color(0xFF12191C),
    onSurfaceVariant: Color(0xFF4D5B62),
    surfaceContainerHighest: Color(0xFFE8EEF0),
    outline: Color(0xFF6F8088),
    outlineVariant: Color(0xFFD3DCDF),
    inverseSurface: Color(0xFF12191C),
    onInverseSurface: Color(0xFFF4F7F8),
  );

  static const dark = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFF86CBDD),
    onPrimary: Color(0xFF06242D),
    primaryContainer: Color(0xFF17404C),
    onPrimaryContainer: Color(0xFFC2E6F0),
    secondary: Color(0xFF86CBDD),
    onSecondary: Color(0xFF06242D),
    secondaryContainer: Color(0xFF17404C),
    onSecondaryContainer: Color(0xFFC2E6F0),
    error: Color(0xFFFF9A90),
    onError: Color(0xFF182023),
    surface: Color(0xFF182023),
    onSurface: Color(0xFFEDF2F3),
    onSurfaceVariant: Color(0xFFA9B6BC),
    surfaceContainerHighest: Color(0xFF232D31),
    outline: Color(0xFF83949B),
    outlineVariant: Color(0xFF303B40),
    inverseSurface: Color(0xFFEDF2F3),
    onInverseSurface: Color(0xFF0F1416),
  );

  /// Dark text on the light primaries of dark mode.
  static const onDarkPrimary = Color(0xFF14181A);

  static const racing = SkinPalette(
    tint: Color(0xFF3A3F47),
    primary: Color(0xFFB3121B),
    container: Color(0xFFFBDDDD),
    onContainer: Color(0xFF5C060B),
    darkPrimary: Color(0xFFFF8A80),
    darkContainer: Color(0xFF5A1519),
    darkOnContainer: Color(0xFFFFDAD6),
  );

  static const love = SkinPalette(
    tint: Color(0xFFB0245A),
    primary: Color(0xFFB0245A),
    container: Color(0xFFFCDCE8),
    onContainer: Color(0xFF55072A),
    darkPrimary: Color(0xFFFFB1C8),
    darkContainer: Color(0xFF611536),
    darkOnContainer: Color(0xFFFFD9E3),
  );

  static const space = SkinPalette(
    tint: Color(0xFF4A3DB8),
    primary: Color(0xFF4A3DB8),
    container: Color(0xFFE4E0FC),
    onContainer: Color(0xFF1D1566),
    darkPrimary: Color(0xFFBFB6FF),
    darkContainer: Color(0xFF2F2673),
    darkOnContainer: Color(0xFFE4E0FF),
  );

  static const forest = SkinPalette(
    tint: Color(0xFF2F6B35),
    primary: Color(0xFF2F6B35),
    container: Color(0xFFDCEFD9),
    onContainer: Color(0xFF0F3A16),
    darkPrimary: Color(0xFF9AD49A),
    darkContainer: Color(0xFF1E4A25),
    darkOnContainer: Color(0xFFC4EFC0),
  );

  static const ocean = SkinPalette(
    tint: Color(0xFF0A63B0),
    primary: Color(0xFF0A63B0),
    container: Color(0xFFD6E9FB),
    onContainer: Color(0xFF05335C),
    darkPrimary: Color(0xFF93CBFF),
    darkContainer: Color(0xFF0E4572),
    darkOnContainer: Color(0xFFD1E8FF),
  );
}

/// The colours a theme changes. `tint` is washed over the neutrals.
@immutable
class SkinPalette {
  const SkinPalette({
    required this.tint,
    required this.primary,
    required this.container,
    required this.onContainer,
    required this.darkPrimary,
    required this.darkContainer,
    required this.darkOnContainer,
  });

  final Color tint, primary, container, onContainer;
  final Color darkPrimary, darkContainer, darkOnContainer;
}

/// Strong colour belongs to priority alone. Levels are 1 to 3.
@immutable
class PriorityColors extends ThemeExtension<PriorityColors> {
  const PriorityColors({
    required this.normal,
    required this.high,
    required this.highSoft,
    required this.veryHigh,
    required this.veryHighSoft,
  });

  static const light = PriorityColors(
    normal: Color(0xFF56666E),
    high: Color(0xFF964700),
    highSoft: Color(0xFFFCEBD3),
    veryHigh: Color(0xFFA81E18),
    veryHighSoft: Color(0xFFFBE3E0),
  );

  static const dark = PriorityColors(
    normal: Color(0xFFA3B2B9),
    high: Color(0xFFF5B04C),
    highSoft: Color(0xFF3B2A10),
    veryHigh: Color(0xFFFF9A90),
    veryHighSoft: Color(0xFF45191A),
  );

  final Color normal, high, highSoft, veryHigh, veryHighSoft;

  Color of(int level) => switch (level) {
        1 => normal,
        2 => high,
        _ => veryHigh,
      };

  /// Fill behind a selected segment or a priority message.
  Color? softOf(int level) => switch (level) {
        1 => null,
        2 => highSoft,
        _ => veryHighSoft,
      };

  @override
  PriorityColors copyWith() => this;

  @override
  PriorityColors lerp(PriorityColors? other, double t) {
    if (other == null) return this;
    return PriorityColors(
      normal: Color.lerp(normal, other.normal, t)!,
      high: Color.lerp(high, other.high, t)!,
      highSoft: Color.lerp(highSoft, other.highSoft, t)!,
      veryHigh: Color.lerp(veryHigh, other.veryHigh, t)!,
      veryHighSoft: Color.lerp(veryHighSoft, other.veryHighSoft, t)!,
    );
  }
}
