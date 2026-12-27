import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The USync mark drawn in code, so that it can be animated: a U and a dot.
class UMarkPainter extends CustomPainter {
  const UMarkPainter({
    required this.color,
    required this.dotColor,
    this.from = 0,
    this.to = 1,
    this.dotLift = 0,
    this.dotScale = 1,
    this.track,
  });

  final Color color;
  final Color dotColor;

  /// The part of the U that is drawn, as fractions of its length.
  final double from, to;

  /// How far the dot is above its place, as a fraction of the size.
  final double dotLift;
  final double dotScale;

  /// A faint whole U behind the drawn part.
  final Color? track;

  @override
  void paint(Canvas canvas, Size size) {
    // Measured on the 512 point logo.
    canvas.scale(size.shortestSide / 512);
    final u = Path()
      ..moveTo(110.5, 86.5)
      ..lineTo(110.5, 285)
      ..arcTo(
        Rect.fromCircle(center: const Offset(251.25, 285), radius: 140.75),
        math.pi,
        -math.pi,
        false,
      )
      ..lineTo(392, 262);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 109
      ..strokeCap = StrokeCap.round;
    final behind = track;
    if (behind != null) canvas.drawPath(u, stroke..color = behind);
    if (to > from) {
      stroke.color = color;
      for (final metric in u.computeMetrics()) {
        canvas.drawPath(
          metric.extractPath(metric.length * from, metric.length * to),
          stroke,
        );
      }
    }
    if (dotScale > 0) {
      canvas.drawCircle(
        Offset(392, 96 - dotLift * 512),
        64 * dotScale,
        Paint()..color = dotColor,
      );
    }
  }

  @override
  bool shouldRepaint(UMarkPainter old) =>
      old.from != from ||
      old.to != to ||
      old.dotLift != dotLift ||
      old.dotScale != dotScale ||
      old.color != color ||
      old.dotColor != dotColor;
}
