import 'package:flutter/material.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../domain/event.dart';
import '../event_accent.dart';
import '../event_labels.dart';

/// One priority choice with its colour and what it does.
class PriorityTile extends StatelessWidget {
  const PriorityTile({
    super.key,
    required this.priority,
    required this.selected,
    required this.onTap,
  });

  final EventPriority priority;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = accentFor(context, priority);
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? accent.withValues(alpha: 0.10) : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radius),
          side: BorderSide(
            color: selected ? accent : theme.colorScheme.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          onTap: onTap,
          leading: Icon(priority.icon, color: accent),
          title: Text(priority.label),
          subtitle: Text(priority.behavior),
          trailing: selected ? Icon(Icons.check_circle, color: accent) : null,
        ),
      ),
    );
  }
}
