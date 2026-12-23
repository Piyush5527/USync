import 'package:flutter/material.dart';

import '../../../../shared/widgets/widgets.dart';
import '../../domain/event.dart';
import '../event_labels.dart';

/// The priority mark with its word.
class PriorityBadge extends StatelessWidget {
  const PriorityBadge(this.priority, {super.key});

  final EventPriority priority;

  @override
  Widget build(BuildContext context) =>
      PriorityMark(level: priority.index + 1, label: priority.label);
}
