import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../shared/widgets/widgets.dart';
import '../domain/message.dart';

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    required this.mine,
    required this.time,
    this.showSender = true,
    this.onTap,
  });

  final RoomMessage message;
  final bool mine;
  final String time;

  /// Only the first of a run from one person shows the name.
  final bool showSender;

  /// Opens read receipts for your own message.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final high = message.priority == MessagePriority.high;
    final background = high
        ? theme.extension<PriorityColors>()!.highSoft
        : mine
            ? scheme.primaryContainer
            : scheme.surface;
    final muted =
        theme.textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant);
    final read = message.recipientUids.where(message.readBy.containsKey).length;
    const large = Radius.circular(AppSpacing.radius);
    const tail = Radius.circular(AppSpacing.radiusSm);

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.82),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Material(
            color: background,
            borderRadius: BorderRadius.only(
              topLeft: large,
              topRight: large,
              bottomLeft: mine ? large : tail,
              bottomRight: mine ? tail : large,
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md, vertical: AppSpacing.sm + 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!mine && showSender)
                      Text(message.senderName,
                          style: theme.textTheme.labelLarge),
                    if (high)
                      const PriorityMark(level: 2, label: 'High priority'),
                    Text(message.text, style: theme.textTheme.bodyLarge),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      mine && message.recipientUids.isNotEmpty
                          ? '$time · Read by $read of '
                              '${message.recipientUids.length}'
                          : time,
                      style: muted,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
