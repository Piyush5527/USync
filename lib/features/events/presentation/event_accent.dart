import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../domain/event.dart';

/// The colour that stands for a priority, or for an occasion when null.
Color accentFor(BuildContext context, EventPriority? priority) {
  final color = switch (priority) {
    null => AppColors.occasion,
    EventPriority.normal => AppColors.brand,
    EventPriority.high => AppColors.high,
    EventPriority.veryHigh => AppColors.veryHigh,
  };
  // Lighter in dark mode so it stays readable.
  return Theme.of(context).brightness == Brightness.dark
      ? Color.lerp(color, Colors.white, 0.45)!
      : color;
}
