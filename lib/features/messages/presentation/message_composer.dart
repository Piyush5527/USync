import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../shared/widgets/widgets.dart';
import '../domain/message.dart';

/// A rounded message field with a high-priority switch and a send button.
class MessageComposer extends StatelessWidget {
  const MessageComposer({
    super.key,
    required this.controller,
    required this.high,
    required this.onHighChanged,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool high;
  final ValueChanged<bool> onHighChanged;

  /// Null while sending.
  final VoidCallback? onSend;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final priorities = theme.extension<PriorityColors>()!;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Material(
              color: high ? priorities.highSoft : theme.colorScheme.surface,
              elevation: 1,
              borderRadius: BorderRadius.circular(24),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (high)
                    const Padding(
                      padding: EdgeInsets.fromLTRB(
                          AppSpacing.md, AppSpacing.sm, AppSpacing.md, 0),
                      child: PriorityMark(
                          level: 2, label: 'High: repeats until read'),
                    ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: controller,
                          minLines: 1,
                          maxLines: 4,
                          maxLength: maxMessageLength,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            hintText: 'Message',
                            counterText: '',
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding: EdgeInsets.symmetric(
                                horizontal: AppSpacing.md, vertical: 12),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip:
                            high ? 'High priority is on' : 'Make high priority',
                        isSelected: high,
                        color: high
                            ? priorities.high
                            : theme.colorScheme.onSurfaceVariant,
                        icon: const Icon(Icons.priority_high),
                        onPressed: () => onHighChanged(!high),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          IconButton.filled(
            tooltip: 'Send',
            constraints: const BoxConstraints.tightFor(
                width: AppSpacing.touch, height: AppSpacing.touch),
            icon: const Icon(Icons.send),
            onPressed: onSend,
          ),
        ],
      ),
    );
  }
}
