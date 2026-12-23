import 'package:flutter/material.dart';

import '../../../app/theme/app_spacing.dart';
import '../domain/message.dart';

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    required this.mine,
    required this.time,
    this.onTap,
  });

  final RoomMessage message;
  final bool mine;
  final String time;

  /// Opens read receipts for your own message.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final background = mine ? scheme.primary : scheme.surfaceContainerHighest;
    final foreground = mine ? scheme.onPrimary : scheme.onSurface;
    final small = theme.textTheme.labelSmall
        ?.copyWith(color: foreground.withValues(alpha: 0.75));
    final read = message.recipientUids.where(message.readBy.containsKey).length;

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Material(
            color: background,
            borderRadius: BorderRadius.circular(AppSpacing.radius),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.sm + 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!mine)
                      Text(message.senderName,
                          style: small?.copyWith(fontWeight: FontWeight.bold)),
                    if (message.priority == MessagePriority.high)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.priority_high,
                              size: 14, color: foreground),
                          Text('Important', style: small),
                        ],
                      ),
                    Text(message.text, style: TextStyle(color: foreground)),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      mine && message.recipientUids.isNotEmpty
                          ? '$time · Read by $read of '
                              '${message.recipientUids.length}'
                          : time,
                      style: small,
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
