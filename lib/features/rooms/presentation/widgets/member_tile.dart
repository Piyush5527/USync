import 'package:flutter/material.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../domain/room.dart';

enum MemberAction { makeHost, remove }

class MemberTile extends StatelessWidget {
  const MemberTile({
    super.key,
    required this.member,
    required this.isMe,
    this.onAction,
  });

  final RoomMember member;
  final bool isMe;

  /// Null when the viewer cannot manage this member (only the host can).
  final ValueChanged<MemberAction>? onAction;

  @override
  Widget build(BuildContext context) {
    final name = member.displayName.isEmpty ? 'Member' : member.displayName;
    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: [
          UserAvatar(name: name, photoUrl: member.photoUrl),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              isMe ? '$name (you)' : name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (member.isHost)
            const AppBadge(label: 'Host', icon: Icons.star_outline),
          if (onAction != null)
            PopupMenuButton<MemberAction>(
              tooltip: 'Manage $name',
              onSelected: onAction,
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: MemberAction.makeHost,
                  child: Text('Make host'),
                ),
                PopupMenuItem(
                  value: MemberAction.remove,
                  child: Text('Remove from room'),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
