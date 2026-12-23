import 'package:flutter/material.dart';

import '../../../../shared/widgets/widgets.dart';
import '../../domain/event.dart';
import '../event_accent.dart';
import '../event_labels.dart';

/// Priority is shown with an icon and a label, never colour alone.
class PriorityBadge extends StatelessWidget {
  const PriorityBadge(this.priority, {super.key});

  final EventPriority priority;

  @override
  Widget build(BuildContext context) {
    final accent = accentFor(context, priority);
    return AppBadge(
      label: priority.label,
      icon: priority.icon,
      background: accent.withValues(alpha: 0.12),
      foreground: accent,
    );
  }
}
