import 'package:flutter/material.dart';

/// A faint doodle wallpaper, drawn in code.
class DoodleBackground extends StatelessWidget {
  const DoodleBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return ColoredBox(
      color: dark
          ? theme.scaffoldBackgroundColor
          : theme.colorScheme.surfaceContainerHighest,
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: CustomPaint(
              painter: _DoodlePainter(
                  theme.colorScheme.onSurface.withValues(alpha: 0.06)),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _DoodlePainter extends CustomPainter {
  const _DoodlePainter(this.color);

  final Color color;

  static const _cell = 56.0;
  static const _icons = [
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
  void paint(Canvas canvas, Size size) {
    final glyphs = [
      for (final icon in _icons)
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
        final n = row * 3 + column * 5;
        canvas.save();
        // Every other row is shifted and each doodle tilted a little.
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
  bool shouldRepaint(_DoodlePainter old) => old.color != color;
}
