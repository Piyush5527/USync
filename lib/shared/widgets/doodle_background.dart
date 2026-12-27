import 'package:flutter/material.dart';

import '../../app/theme/app_skin.dart';

const _pageStrength = 0.12;
const _chatStrength = 0.17;

/// The chat wallpaper: the theme's own, or faint doodles.
class DoodleBackground extends StatelessWidget {
  const DoodleBackground({super.key, required this.child});

  final Widget child;

  static const _doodles = [
    Icons.favorite_border,
    Icons.chat_bubble_outline,
    Icons.star_border,
    Icons.cake_outlined,
    Icons.calendar_today_outlined,
    Icons.local_cafe_outlined,
    Icons.music_note_outlined,
    Icons.notifications_none,
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final skin = theme.extension<SkinStyle>();
    if (skin != null && skin.icons.isNotEmpty) {
      return _Wallpaper(
        color: skin.background,
        ink: skin.ink.withValues(alpha: _chatStrength),
        icons: skin.icons,
        child: child,
      );
    }
    return _Wallpaper(
      color: theme.brightness == Brightness.dark
          ? theme.scaffoldBackgroundColor
          : theme.colorScheme.surfaceContainerHighest,
      ink: theme.colorScheme.onSurface.withValues(alpha: 0.06),
      icons: _doodles,
      child: child,
    );
  }
}

/// Behind a whole page; plain unless the theme has a wallpaper.
class SkinBackground extends StatelessWidget {
  const SkinBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final skin = Theme.of(context).extension<SkinStyle>()!;
    return _Wallpaper(
      color: skin.background,
      ink: skin.ink.withValues(alpha: _pageStrength),
      icons: skin.icons,
      child: child,
    );
  }
}

/// Keeps the same widget tree with or without icons, so switching themes does
/// not reset the page.
class _Wallpaper extends StatelessWidget {
  const _Wallpaper({
    required this.color,
    required this.ink,
    required this.icons,
    required this.child,
  });

  final Color color;
  final Color ink;
  final List<IconData> icons;
  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: color,
        child: Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: CustomPaint(
                painter: icons.isEmpty ? null : _IconPainter(icons, ink),
              ),
            ),
            child,
          ],
        ),
      );
}

class _IconPainter extends CustomPainter {
  const _IconPainter(this.icons, this.color);

  final List<IconData> icons;
  final Color color;

  static const _cell = 56.0;

  @override
  void paint(Canvas canvas, Size size) {
    final glyphs = [
      for (final icon in icons)
        TextPainter(
          text: TextSpan(
            text: String.fromCharCode(icon.codePoint),
            style: TextStyle(
                fontFamily: icon.fontFamily, fontSize: 22, color: color),
          ),
          textDirection: TextDirection.ltr,
        )..layout(),
    ];
    for (var row = 0; row * _cell < size.height; row++) {
      for (var column = 0; column * _cell < size.width + _cell; column++) {
        final n = row * 3 + column * 7;
        canvas.save();
        // Every other row is shifted and each icon tilted a little.
        canvas.translate(
          column * _cell - (row.isOdd ? _cell / 2 : 0) + _cell / 2,
          row * _cell + _cell / 2,
        );
        canvas.rotate((n % 5 - 2) * 0.18);
        final glyph = glyphs[n % glyphs.length];
        glyph.paint(canvas, Offset(-glyph.width / 2, -glyph.height / 2));
        canvas.restore();
      }
    }
    for (final glyph in glyphs) {
      glyph.dispose();
    }
  }

  @override
  bool shouldRepaint(_IconPainter old) =>
      old.color != color || old.icons != icons;
}
