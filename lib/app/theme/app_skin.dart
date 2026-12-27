import 'package:flutter/material.dart';

import 'app_colors.dart';

/// A look for the whole app: colours and a wallpaper of icons. Each is
/// personal to this phone.
enum AppSkin {
  classic('Default', null, []),
  racing('Racing', AppColors.racing, [
    Icons.sports_score,
    Icons.sports_motorsports_outlined,
    Icons.speed,
    Icons.emoji_events_outlined,
    Icons.flag_outlined,
  ]),
  love('Love', AppColors.love, [
    Icons.favorite_border,
    Icons.local_florist_outlined,
    Icons.favorite,
    Icons.mail_outline,
    Icons.cake_outlined,
  ]),
  space('Space', AppColors.space, [
    Icons.rocket_launch_outlined,
    Icons.star_border,
    Icons.public,
    Icons.dark_mode_outlined,
    Icons.auto_awesome_outlined,
  ]),
  forest('Forest', AppColors.forest, [
    Icons.park_outlined,
    Icons.eco_outlined,
    Icons.forest_outlined,
    Icons.pets_outlined,
    Icons.local_florist_outlined,
  ]),
  ocean('Ocean', AppColors.ocean, [
    Icons.waves,
    Icons.sailing_outlined,
    Icons.water_drop_outlined,
    Icons.anchor,
    Icons.set_meal_outlined,
  ]);

  const AppSkin(this.label, this.palette, this.icons);

  final String label;

  /// Null keeps the design system's own colours.
  final SkinPalette? palette;
  final List<IconData> icons;
}

/// What the wallpaper is drawn with.
@immutable
class SkinStyle extends ThemeExtension<SkinStyle> {
  const SkinStyle({
    required this.background,
    required this.ink,
    required this.icons,
  });

  final Color background;
  final Color ink;

  /// Empty for no wallpaper.
  final List<IconData> icons;

  @override
  SkinStyle copyWith() => this;

  @override
  SkinStyle lerp(SkinStyle? other, double t) {
    if (other == null) return this;
    return SkinStyle(
      background: Color.lerp(background, other.background, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      icons: t < 0.5 ? icons : other.icons,
    );
  }
}
