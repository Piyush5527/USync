import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import 'priority_mark.dart';

typedef PriorityOption<T> = ({T value, int level, String label});

/// Segmented control for choosing a priority.
class PriorityPicker<T> extends StatelessWidget {
  const PriorityPicker({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final List<PriorityOption<T>> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.extension<PriorityColors>()!;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xs),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      ),
      // Wraps instead of cutting labels off at large font sizes.
      child: Wrap(
        alignment: WrapAlignment.spaceEvenly,
        spacing: AppSpacing.xs,
        children: [
          for (final option in options) _segment(context, option, colors),
        ],
      ),
    );
  }

  Widget _segment(
    BuildContext context,
    PriorityOption<T> option,
    PriorityColors colors,
  ) {
    final selected = option.value == value;
    final color = colors.of(option.level);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected
            ? colors.softOf(option.level) ??
                Theme.of(context).colorScheme.surface
            : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          side: BorderSide(
              color: selected ? color : Colors.transparent, width: 2),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onChanged(option.value),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppSpacing.touch),
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: AppSpacing.sm + 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PriorityMark(
                      level: option.level,
                      label: option.label,
                      showLabel: false),
                  const SizedBox(width: AppSpacing.sm),
                  Text(option.label,
                      style: Theme.of(context)
                          .textTheme
                          .labelLarge
                          ?.copyWith(color: selected ? color : null)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
