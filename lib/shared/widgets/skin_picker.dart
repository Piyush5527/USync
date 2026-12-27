import 'package:flutter/material.dart';

import '../../app/theme/app_skin.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_theme.dart';

/// Small previews of every theme, three in a row.
class SkinPicker extends StatelessWidget {
  const SkinPicker({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final AppSkin selected;
  final ValueChanged<AppSkin> onSelected;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final width = (constraints.maxWidth - 2 * AppSpacing.sm) / 3;
          return Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final skin in AppSkin.values)
                SizedBox(width: width, child: _tile(context, skin)),
            ],
          );
        },
      );

  Widget _tile(BuildContext context, AppSkin skin) {
    final theme = Theme.of(context);
    final colors = AppTheme.colorsFor(skin, theme.brightness);
    final chosen = skin == selected;
    final radius = BorderRadius.circular(AppSpacing.radiusMd);
    return Semantics(
      button: true,
      selected: chosen,
      child: Material(
        color: colors.background,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color:
                chosen ? colors.scheme.primary : colors.scheme.outlineVariant,
            width: chosen ? 2.5 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: () => onSelected(skin),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
            child: Column(
              children: [
                Icon(
                  chosen
                      ? Icons.check_circle
                      : skin.icons.firstOrNull ?? Icons.circle,
                  color: colors.scheme.primary,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  skin.label,
                  style: theme.textTheme.labelMedium
                      ?.copyWith(color: colors.scheme.onSurface),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
