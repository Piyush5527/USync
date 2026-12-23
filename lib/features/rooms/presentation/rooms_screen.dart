import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../shared/widgets/widgets.dart';
import '../domain/room.dart';
import 'create_room_dialog.dart';
import 'join_room_dialog.dart';
import 'rooms_providers.dart';

class RoomsScreen extends ConsumerWidget {
  const RoomsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Rooms')),
      body: Column(
        children: [
          Expanded(
            child: AsyncValueView<List<RoomMembership>>(
              value: ref.watch(myRoomsProvider),
              onRetry: () => ref.invalidate(myRoomsProvider),
              data: (rooms) => rooms.isEmpty
                  ? const EmptyState(
                      icon: Icons.groups_outlined,
                      title: 'No rooms yet',
                      message: 'Create a room for you and the people close to '
                          'you, or join one with an invitation code.',
                    )
                  : ListView(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      children: [
                        ListGroup(
                          indent: 56,
                          children: [
                            for (final room in rooms) _RoomCard(room: room),
                          ],
                        ),
                      ],
                    ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Join with code',
                      variant: AppButtonVariant.secondary,
                      onPressed: () =>
                          _open(context, showJoinRoomDialog(context)),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: AppButton(
                      label: 'Create room',
                      onPressed: () =>
                          _open(context, showCreateRoomDialog(context)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> _open(BuildContext context, Future<String?> dialog) async {
  final id = await dialog;
  if (id != null && context.mounted) context.push('/rooms/$id');
}

class _RoomCard extends StatelessWidget {
  const _RoomCard({required this.room});

  final RoomMembership room;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => context.push('/rooms/${room.roomId}'),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            Icon(Icons.groups_outlined,
                color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                room.name,
                style: Theme.of(context).textTheme.titleMedium,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (room.role == RoomRole.host)
              const AppBadge(label: 'Host', icon: Icons.star_outline),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}
