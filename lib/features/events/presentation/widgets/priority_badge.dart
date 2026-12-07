import 'package:flutter/material.dart';

import '../../../../shared/widgets/widgets.dart';
import '../../domain/event.dart';
import '../event_labels.dart';

/// Priority is shown with an icon and a label, never colour alone.
class PriorityBadge extends StatelessWidget {
  const PriorityBadge(this.priority, {super.key});

  final EventPriority priority;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (background, foreground) = switch (priority) {
      EventPriority.normal => (
          scheme.surfaceContainerHighest,
          scheme.onSurfaceVariant
        ),
      EventPriority.high => (
          scheme.tertiaryContainer,
          scheme.onTertiaryContainer
        ),
      EventPriority.veryHigh => (
          scheme.errorContainer,
          scheme.onErrorContainer
        ),
    };
    return AppBadge(
      label: priority.label,
      icon: priority.icon,
      background: background,
      foreground: foreground,
    );
  }
}
