import 'package:flutter/material.dart';

import '../../app/theme/app_spacing.dart';

/// A progress bar with one segment per place, so they can be counted.
class SlotsBar extends StatelessWidget {
  const SlotsBar({super.key, required this.filled, required this.total});

  final int filled;
  final int total;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: '$filled of $total places taken',
      child: Row(
        children: [
          for (var i = 0; i < total; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Container(
                height: 10,
                decoration: BoxDecoration(
                  color: i < filled
                      ? scheme.primary
                      : scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
