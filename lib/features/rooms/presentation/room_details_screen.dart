import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/failure.dart';
import '../../../shared/widgets/widgets.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../photos/presentation/change_photo.dart';
import '../domain/room.dart';
import 'rooms_providers.dart';
import 'widgets/member_tile.dart';

class RoomDetailsScreen extends ConsumerWidget {
  const RoomDetailsScreen({super.key, required this.roomId});

  final String roomId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(roomProvider(roomId));
    final room = value.valueOrNull;
    final me = ref.watch(currentUserProvider);
    final isHost = me != null && room?.hostUid == me.uid;
    final busy = ref.watch(roomCommandsProvider).isLoading;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Room info'),
        actions: [
          if (room != null && isHost)
            IconButton(
              tooltip: 'Invite',
              icon: const Icon(Icons.person_add_alt_1),
              onPressed: busy ? null : () => _createInvite(context, ref, room),
            ),
        ],
      ),
      bottomNavigationBar: room == null
          ? null
          : BottomAction(
              child: AppButton(
                label: 'Leave room',
                icon: Icons.logout,
                variant: AppButtonVariant.danger,
                onPressed: busy ? null : () => _leave(context, ref, room),
              ),
            ),
      body: AsyncValueView<Room?>(
        value: value,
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
  AppToast.of(context)
      .show(error == null ? 'Something went wrong.' : failureMessage(error));
}

Future<void> _createInvite(
    BuildContext context, WidgetRef ref, Room room) async {
  if (room.memberCount >= maxRoomMembers) {
    return AppToast.of(context).show('This room is full.');
  }
  final codes = ref.read(inviteCodeStoreProvider);
  final invite = await ref
      .read(roomCommandsProvider.notifier)
      .run((actions) => actions.createInvite(room.id));
  if (invite != null) {
    await codes.save(invite.inviteId, invite.token, invite.expiresAt);
  }
  if (!context.mounted) return;
  if (invite == null) return _showFailure(context, ref);
  await _showCode(context, invite.token, invite.expiresAt);
}

Future<void> _showCode(BuildContext context, String code, DateTime expiresAt) =>
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Invitation code'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText(
              code,
              style: Theme.of(dialogContext)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(letterSpacing: 4),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Anyone with this code can join until '
              '${_date(dialogContext, expiresAt)}, unless you cancel it.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: code));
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

Future<void> _leave(BuildContext context, WidgetRef ref, Room room) async {
  final confirmed = await showConfirmDialog(
    context,
    title: 'Leave "${room.name}"?',
    message: 'You will lose access to this room. Your personal events are '
        'not affected.',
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

class _RoomBody extends ConsumerWidget {
  const _RoomBody({required this.room});

  final Room room;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider);
    final isHost = me != null && room.hostUid == me.uid;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Center(
          child: EditableAvatar(
            label: 'Change room photo',
            avatar: RoomAvatar(photoUrl: room.photoUrl, radius: 48),
            onEdit: () => changePhoto(
              context,
              ref,
              canRemove: room.photoUrl != null,
              save: (photos, photo) => photos.setRoomPhoto(room.id, photo),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(room.name,
            style: Theme.of(context).textTheme.headlineSmall,
            textAlign: TextAlign.center),
        const SizedBox(height: AppSpacing.md),
        _Capacity(count: room.memberCount),
        const SizedBox(height: AppSpacing.lg),
        const SectionHeader('Members'),
        const SizedBox(height: AppSpacing.sm),
        _Members(room: room, myUid: me?.uid, isHost: isHost),
        if (isHost) _Invites(roomId: room.id),
      ],
    );
  }
}

/// How many have joined and how many places are left.
class _Capacity extends StatelessWidget {
  const _Capacity({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final left = maxRoomMembers - count;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.group_outlined,
                  size: 28, color: theme.colorScheme.primary),
              const SizedBox(width: AppSpacing.sm),
              Text('$count of $maxRoomMembers members',
                  style: theme.textTheme.titleLarge),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          SlotsBar(filled: count, total: maxRoomMembers),
          const SizedBox(height: AppSpacing.sm),
          Text(
            switch (left) {
              <= 0 => 'The room is full.',
              1 => '1 place left',
              _ => '$left places left',
            },
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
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
      data: (members) => ListGroup(
        indent: 72,
        children: [
          for (final member in members)
            MemberTile(
              member: member,
              isMe: member.uid == myUid,
              onAction: isHost && !member.isHost
                  ? (action) => _handle(context, ref, member, action)
                  : null,
            ),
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
    final codes = ref.watch(inviteCodeStoreProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.lg),
        const SectionHeader('Invitation codes'),
        const SizedBox(height: AppSpacing.sm),
        ListGroup(
          children: [
            for (final invite in active)
              _row(context, ref, invite, codes.codeFor(invite.id)),
          ],
        ),
      ],
    );
  }

  /// Tap to see the code again, if this phone made it.
  Widget _row(
    BuildContext context,
    WidgetRef ref,
    InviteSummary invite,
    String? code,
  ) {
    final uses = invite.useCount == 1 ? 'time' : 'times';
    return ListTile(
      onTap: code == null
          ? null
          : () => _showCode(context, code, invite.expiresAt),
      title: Text(code ?? 'Made on another phone'),
      subtitle: Text('Expires ${_date(context, invite.expiresAt)} · '
          'used ${invite.useCount} $uses'),
      trailing: TextButton(
        onPressed: () async {
          final store = ref.read(inviteCodeStoreProvider);
          final done = await ref
              .read(roomCommandsProvider.notifier)
              .runVoid((a) => a.revokeInvite(roomId, invite.id));
          if (done) await store.remove(invite.id);
          if (!done && context.mounted) _showFailure(context, ref);
        },
        child: const Text('Cancel'),
      ),
    );
  }
}
