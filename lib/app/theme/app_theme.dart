import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../shared/widgets/doodle_background.dart';
import 'app_colors.dart';
import 'app_skin.dart';
import 'app_spacing.dart';

/// Applies the app font to a text theme.
typedef FontBuilder = TextTheme Function(TextTheme base);

abstract final class AppTheme {
  static ThemeData light({AppSkin skin = AppSkin.classic, FontBuilder? font}) =>
      _build(skin, Brightness.light, font);

  static ThemeData dark({AppSkin skin = AppSkin.classic, FontBuilder? font}) =>
      _build(skin, Brightness.dark, font);

  /// The colours of a theme, also used to preview it.
  static ({ColorScheme scheme, Color background}) colorsFor(
    AppSkin skin,
    Brightness brightness,
  ) {
    final dark = brightness == Brightness.dark;
    final base = dark ? AppColors.dark : AppColors.light;
    final ground = dark ? AppColors.darkBackground : AppColors.lightBackground;
    final palette = skin.palette;
    if (palette == null) return (scheme: base, background: ground);

    Color wash(Color neutral, double strength) =>
        Color.alphaBlend(palette.tint.withValues(alpha: strength), neutral);
    final primary = dark ? palette.darkPrimary : palette.primary;
    final container = dark ? palette.darkContainer : palette.container;
    final onContainer = dark ? palette.darkOnContainer : palette.onContainer;
    return (
      scheme: base.copyWith(
        primary: primary,
        onPrimary: dark ? AppColors.onDarkPrimary : base.onPrimary,
        primaryContainer: container,
        onPrimaryContainer: onContainer,
        secondary: primary,
        onSecondary: dark ? AppColors.onDarkPrimary : base.onSecondary,
        secondaryContainer: container,
        onSecondaryContainer: onContainer,
        surface: wash(base.surface, dark ? 0.08 : 0.02),
        surfaceContainerHighest:
            wash(base.surfaceContainerHighest, dark ? 0.10 : 0.06),
        outlineVariant: wash(base.outlineVariant, 0.12),
      ),
      background: wash(ground, dark ? 0.08 : 0.05),
    );
  }

  static TextTheme _textTheme(Color ink) {
    TextStyle s(double size, double line, FontWeight weight, double spacing) =>
        TextStyle(
          fontSize: size,
          height: line / size,
          fontWeight: weight,
          letterSpacing: spacing,
          color: ink,
        );
    final display = s(32, 38, FontWeight.w700, -0.64);
    final headline = s(24, 30, FontWeight.w700, -0.24);
    final title = s(18, 24, FontWeight.w600, 0);
    final bodyLarge = s(16, 24, FontWeight.w400, 0);
    final body = s(14, 20, FontWeight.w400, 0);
    final label = s(14, 20, FontWeight.w600, 0);
    final caption = s(12, 16, FontWeight.w500, 0);
    return TextTheme(
      displaySmall: display,
      headlineMedium: headline,
      headlineSmall: headline,
      titleLarge: title,
      titleMedium: bodyLarge,
      titleSmall: label,
      bodyLarge: bodyLarge,
      bodyMedium: body,
      bodySmall: caption,
      labelLarge: label,
      labelMedium: caption,
      labelSmall: caption,
    );
  }

  static ThemeData _build(
    AppSkin skin,
    Brightness brightness,
    FontBuilder? font,
  ) {
    final (scheme: c, :background) = colorsFor(skin, brightness);
    final dark = brightness == Brightness.dark;
    final priority = dark ? PriorityColors.dark : PriorityColors.light;
    // With a wallpaper, each page paints it and the scaffold stays clear.
    final patterned = skin.icons.isNotEmpty;
    final pageColor = patterned ? Colors.transparent : background;
    final base = _textTheme(c.onSurface);
    final text = font == null ? base : font(base);
    final md = RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd));
    final lg = RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radius));
    const button = Size(64, AppSpacing.touch);
    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: BorderSide(color: color, width: width),
        );

    return ThemeData(
      useMaterial3: true,
      colorScheme: c,
      scaffoldBackgroundColor: pageColor,
      pageTransitionsTheme: _pageTransitions,
      textTheme: text,
      extensions: [
        priority,
        SkinStyle(background: background, ink: c.primary, icons: skin.icons),
      ],
      appBarTheme: AppBarTheme(
        backgroundColor: pageColor,
        // A clear bar would otherwise pick light status icons on light.
        systemOverlayStyle: !patterned
            ? null
            : (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark),
        foregroundColor: c.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.headlineSmall,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
            minimumSize: button, shape: md, textStyle: text.labelLarge),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: button,
          shape: md,
          foregroundColor: c.onSurface,
          side: BorderSide(color: c.outline),
          textStyle: text.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
            minimumSize: button, shape: md, textStyle: text.labelLarge),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surfaceContainerHighest,
        hintStyle: text.bodyLarge?.copyWith(color: c.onSurfaceVariant),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: border(c.outline, 1),
        enabledBorder: border(c.outline, 1),
        focusedBorder: border(c.primary, 2),
        errorBorder: border(c.error, 1),
        focusedErrorBorder: border(c.error, 2),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: c.surface,
        indicatorColor: c.primaryContainer,
        elevation: 0,
        labelTextStyle: WidgetStatePropertyAll(text.labelSmall),
      ),
      tabBarTheme: TabBarThemeData(labelStyle: text.labelLarge),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: c.primary,
        foregroundColor: c.onPrimary,
        elevation: 2,
        shape: lg,
        extendedTextStyle: text.labelLarge,
      ),
      cardTheme: CardThemeData(
        color: c.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: lg,
        clipBehavior: Clip.antiAlias,
      ),
      dialogTheme: DialogThemeData(
          backgroundColor: c.surface,
          shape: lg,
          titleTextStyle: text.titleLarge),
      dividerTheme:
          DividerThemeData(color: c.outlineVariant, thickness: 1, space: 1),
    );
  }

  static final _pageTransitions = PageTransitionsTheme(builders: {
    for (final entry in const PageTransitionsTheme().builders.entries)
      entry.key: _WallpaperTransitions(entry.value),
  });
}

/// The platform's own transition, with the theme's wallpaper behind the page.
class _WallpaperTransitions extends PageTransitionsBuilder {
  const _WallpaperTransitions(this._platform);

  final PageTransitionsBuilder _platform;

  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      _platform.delegatedTransition;

  @override
  Duration get transitionDuration => _platform.transitionDuration;

  @override
  Duration get reverseTransitionDuration => _platform.reverseTransitionDuration;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) =>
      _platform.buildTransitions(route, context, animation, secondaryAnimation,
          SkinBackground(child: child));
}
