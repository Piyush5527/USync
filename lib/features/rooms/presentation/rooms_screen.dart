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
      appBar: AppBar(
        title: const Text('Rooms'),
        actions: [
          PopupMenuButton<_RoomMenu>(
            tooltip: 'Room options',
            onSelected: (choice) => _open(
              context,
              switch (choice) {
                _RoomMenu.create => showCreateRoomDialog(context),
                _RoomMenu.join => showJoinRoomDialog(context),
              },
            ),
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: _RoomMenu.create,
                child: Text('Create room'),
              ),
              PopupMenuItem(
                value: _RoomMenu.join,
                child: Text('Join with code'),
              ),
            ],
          ),
        ],
      ),
      body: AsyncValueView<List<RoomMembership>>(
        value: ref.watch(myRoomsProvider),
        onRetry: () => ref.invalidate(myRoomsProvider),
        data: (rooms) => rooms.isEmpty
            ? const EmptyState(
                icon: Icons.groups_outlined,
                title: 'No rooms yet',
                message: 'Tap the three dots at the top to create a room for '
                    'the people close to you, or to join one with a code.',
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
    );
  }
}

enum _RoomMenu { create, join }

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
