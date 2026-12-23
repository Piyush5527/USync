import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_spacing.dart';

/// Applies the app font to a text theme.
typedef FontBuilder = TextTheme Function(TextTheme base);

abstract final class AppTheme {
  static ThemeData light({FontBuilder? font}) => _build(
      AppColors.light, AppColors.lightBackground, PriorityColors.light, font);

  static ThemeData dark({FontBuilder? font}) => _build(
      AppColors.dark, AppColors.darkBackground, PriorityColors.dark, font);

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
    ColorScheme c,
    Color background,
    PriorityColors priority,
    FontBuilder? font,
  ) {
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
      scaffoldBackgroundColor: background,
      textTheme: text,
      extensions: [priority],
      appBarTheme: AppBarTheme(
        backgroundColor: background,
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
}
