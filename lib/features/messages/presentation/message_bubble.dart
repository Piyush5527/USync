import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../shared/widgets/widgets.dart';
import '../domain/message.dart';

/// A chat bubble with a tail, and the time and ticks in its bottom corner.
class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    required this.mine,
    required this.time,
    this.firstOfRun = true,
    this.onTap,
  });

  final RoomMessage message;
  final bool mine;
  final String time;

  /// The first of a run from one person has the tail and the name.
  final bool firstOfRun;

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
    const corner = Radius.circular(AppSpacing.radiusMd);

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: EdgeInsets.only(
          top: firstOfRun ? AppSpacing.sm : 2,
          left: mine ? AppSpacing.xl : AppSpacing.sm,
          right: mine ? AppSpacing.sm : AppSpacing.xl,
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Material(
              color: background,
              elevation: 1,
              shadowColor: scheme.shadow.withValues(alpha: 0.4),
              borderRadius: BorderRadius.only(
                topLeft: !mine && firstOfRun ? Radius.zero : corner,
                topRight: mine && firstOfRun ? Radius.zero : corner,
                bottomLeft: corner,
                bottomRight: corner,
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 6, 8, 5),
                  child: IntrinsicWidth(child: _content(context, high)),
                ),
              ),
            ),
            if (firstOfRun)
              Positioned(
                top: 0,
                left: mine ? null : -7,
                right: mine ? -7 : null,
                child: CustomPaint(
                  size: const Size(8, 10),
                  painter: _TailPainter(background, mine),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _content(BuildContext context, bool high) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!mine && firstOfRun)
          Text(message.senderName,
              style: theme.textTheme.labelLarge
                  ?.copyWith(color: theme.colorScheme.primary)),
        if (high) const PriorityMark(level: 2, label: 'High priority'),
        Stack(
          children: [
            // Room after the text, so the time never covers it.
            Text.rich(
              TextSpan(
                text: message.text,
                children: [
                  WidgetSpan(
                    child: ExcludeSemantics(
                      child: Opacity(
                        opacity: 0,
                        child: Padding(
                          padding: const EdgeInsets.only(left: AppSpacing.sm),
                          child: _meta(context),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              style: theme.textTheme.bodyLarge,
            ),
            Positioned(right: 0, bottom: 0, child: _meta(context)),
          ],
        ),
      ],
    );
  }

  Widget _meta(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(time, style: theme.textTheme.labelSmall?.copyWith(color: muted)),
        if (mine) ...[
          const SizedBox(width: AppSpacing.xs),
          _ticks(theme.colorScheme.primary, muted),
        ],
      ],
    );
  }

  /// One tick: sent. Two: read by someone. Two coloured: read by everyone.
  Widget _ticks(Color everyone, Color muted) {
    final total = message.recipientUids.length;
    final read = message.recipientUids.where(message.readBy.containsKey).length;
    final (icon, color, label) = switch (null) {
      _ when message.sentAt == null => (Icons.schedule, muted, 'Sending'),
      _ when read == 0 => (Icons.done, muted, 'Sent'),
      _ when read < total => (Icons.done_all, muted, 'Read by $read of $total'),
      _ => (Icons.done_all, everyone, 'Read by everyone'),
    };
    return Icon(icon, size: 16, color: color, semanticLabel: label);
  }
}

class _TailPainter extends CustomPainter {
  const _TailPainter(this.color, this.mine);

  final Color color;
  final bool mine;

  @override
  void paint(Canvas canvas, Size size) {
    // Points away from the bubble, towards its owner's side.
    final inner = mine ? 0.0 : size.width;
    final outer = mine ? size.width : 0.0;
    final path = Path()
      ..moveTo(inner, 0)
      ..lineTo(outer, 0)
      ..lineTo(inner, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_TailPainter old) =>
      old.color != color || old.mine != mine;
}
