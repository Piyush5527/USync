import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';

/// Three rising bars: one for normal, two for high, three for very high.
/// Readable without colour.
class PriorityMark extends StatelessWidget {
  const PriorityMark({
    super.key,
    required this.level,
    required this.label,
    this.showLabel = true,
  });

  /// 1 to 3.
  final int level;
  final String label;
  final bool showLabel;

  static const _heights = [6.0, 11.0, 16.0];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.extension<PriorityColors>()!.of(level);
    return Semantics(
      label: showLabel ? null : '$label priority',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < 3; i++)
                Container(
                  width: 4,
                  height: _heights[i],
                  margin: EdgeInsets.only(right: i < 2 ? 2 : 0),
                  decoration: BoxDecoration(
                    color: i < level ? color : theme.colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
            ],
          ),
          if (showLabel) ...[
            const SizedBox(width: AppSpacing.sm),
            Text(label,
                style: theme.textTheme.labelLarge?.copyWith(color: color)),
          ],
        ],
      ),
    );
  }
}
