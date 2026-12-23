import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/failure.dart';
import '../../../shared/widgets/widgets.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/room.dart';
import 'rooms_providers.dart';
import 'widgets/member_tile.dart';

class RoomDetailsScreen extends ConsumerWidget {
  const RoomDetailsScreen({super.key, required this.roomId});

  final String roomId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final room = ref.watch(roomProvider(roomId));
    return Scaffold(
      appBar: AppBar(title: Text(room.valueOrNull?.name ?? 'Room')),
      body: AsyncValueView<Room?>(
        value: room,
        onRetry: () => ref.invalidate(roomProvider(roomId)),
        data: (room) => room == null
            ? const EmptyState(
                icon: Icons.search_off,
                title: 'Room not available',
                message: 'It may have been closed, or you are no longer a '
                    'member.',
              )
            : _RoomBody(room: room),
      ),
    );
  }
}

String _date(BuildContext context, DateTime value) =>
    MaterialLocalizations.of(context).formatMediumDate(value.toLocal());

void _showFailure(BuildContext context, WidgetRef ref) {
  final error = ref.read(roomCommandsProvider).error;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content:
        Text(error == null ? 'Something went wrong.' : failureMessage(error)),
  ));
}

class _RoomBody extends ConsumerWidget {
  const _RoomBody({required this.room});

  final Room room;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider);
    final isHost = me != null && room.hostUid == me.uid;
    final busy = ref.watch(roomCommandsProvider).isLoading;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Text(room.name, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: AppSpacing.sm),
        AppBadge(
          label: '${room.memberCount} of $maxRoomMembers members',
          icon: Icons.group_outlined,
        ),
        const SizedBox(height: AppSpacing.md),
        AppButton(
          label: 'Messages',
          icon: Icons.chat_bubble_outline,
          onPressed: () => context.push('/rooms/${room.id}/chat'),
        ),
        const SizedBox(height: AppSpacing.lg),
        const SectionHeader('Members'),
        const SizedBox(height: AppSpacing.sm),
        _Members(room: room, myUid: me?.uid, isHost: isHost),
        if (isHost) ...[
          const SizedBox(height: AppSpacing.lg),
          const SectionHeader('Invitation codes'),
          const SizedBox(height: AppSpacing.sm),
          const InfoBanner(
            message: 'Anyone with a code can join until it expires (7 days) or '
                'you cancel it. A code is shown only once, when you create it.',
          ),
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: 'Create invitation code',
            icon: Icons.add_link,
            isLoading: busy,
            onPressed: () => _createInvite(context, ref),
          ),
          const SizedBox(height: AppSpacing.sm),
          _Invites(roomId: room.id),
        ],
        const SizedBox(height: AppSpacing.xl),
        AppButton(
          label: 'Leave room',
          icon: Icons.logout,
          variant: AppButtonVariant.secondary,
          onPressed: busy ? null : () => _leave(context, ref),
        ),
        const SizedBox(height: AppSpacing.sm),
        const InfoBanner(
          message: 'Leaving removes your access to this room. Your personal '
              'events are not affected.',
        ),
      ],
    );
  }

  Future<void> _createInvite(BuildContext context, WidgetRef ref) async {
    final invite = await ref
        .read(roomCommandsProvider.notifier)
        .run((actions) => actions.createInvite(room.id));
    if (!context.mounted) return;
    if (invite == null) return _showFailure(context, ref);

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Invitation code'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText(
              invite.token,
              style: const TextStyle(fontFamily: 'monospace'),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Expires on ${_date(dialogContext, invite.expiresAt)}. Copy it '
              'now: it cannot be shown again.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: invite.token));
              if (dialogContext.mounted) {
                AppToast.of(dialogContext).show('Code copied');
              }
            },
            child: const Text('Copy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Future<void> _leave(BuildContext context, WidgetRef ref) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Leave "${room.name}"?',
      message: 'You will lose access to this room.',
      confirmLabel: 'Leave',
    );
    if (!confirmed || !context.mounted) return;

    final router = GoRouter.of(context);
    final toast = AppToast.of(context);
    final done = await ref
        .read(roomCommandsProvider.notifier)
        .runVoid((actions) => actions.leaveRoom(room.id));
    if (!context.mounted) return;
    if (done) {
      router.go('/rooms');
      toast.show('You left the room');
    } else {
      _showFailure(context, ref);
    }
  }
}

class _Members extends ConsumerWidget {
  const _Members(
      {required this.room, required this.myUid, required this.isHost});

  final Room room;
  final String? myUid;
  final bool isHost;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncValueView<List<RoomMember>>(
      value: ref.watch(roomMembersProvider(room.id)),
      onRetry: () => ref.invalidate(roomMembersProvider(room.id)),
      data: (members) => Column(
        children: [
          for (final member in members) ...[
            MemberTile(
              member: member,
              isMe: member.uid == myUid,
              onAction: isHost && !member.isHost
                  ? (action) => _handle(context, ref, member, action)
                  : null,
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ],
      ),
    );
  }

  Future<void> _handle(
    BuildContext context,
    WidgetRef ref,
    RoomMember member,
    MemberAction action,
  ) async {
    final name =
        member.displayName.isEmpty ? 'this member' : member.displayName;
    final remove = action == MemberAction.remove;
    final confirmed = await showConfirmDialog(
      context,
      title: remove ? 'Remove $name?' : 'Make $name the host?',
      message: remove
          ? 'They lose access to this room. Their personal events are not '
              'affected.'
          : 'You will become a regular member and $name will manage the room.',
      confirmLabel: remove ? 'Remove' : 'Make host',
    );
    if (!confirmed || !context.mounted) return;

    final done = await ref.read(roomCommandsProvider.notifier).runVoid(
          (actions) => remove
              ? actions.removeMember(room.id, member.uid)
              : actions.transferHost(room.id, member.uid),
        );
    if (!done && context.mounted) _showFailure(context, ref);
  }
}

class _Invites extends ConsumerWidget {
  const _Invites({required this.roomId});

  final String roomId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider).now();
    final invites =
        ref.watch(roomInvitesProvider(roomId)).valueOrNull ?? const [];
    final active = invites.where((i) => i.isActiveAt(now)).toList();
    if (active.isEmpty) return const SizedBox.shrink();

    return Column(
      children: [
        for (final invite in active)
          AppCard(
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Expires ${_date(context, invite.expiresAt)} · '
                    'used ${invite.useCount} ${invite.useCount == 1 ? 'time' : 'times'}',
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    final done = await ref
                        .read(roomCommandsProvider.notifier)
                        .runVoid((a) => a.revokeInvite(roomId, invite.id));
                    if (!done && context.mounted) _showFailure(context, ref);
                  },
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
