import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../shared/widgets/widgets.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../rooms/presentation/rooms_providers.dart';
import '../domain/todo.dart';
import 'list_dialogs.dart';
import 'lists_providers.dart';

class ListsScreen extends ConsumerWidget {
  const ListsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(currentUserProvider)?.uid ?? '';
    final rooms = {
      for (final r in ref.watch(myRoomsProvider).valueOrNull ?? const [])
        r.roomId: r.name,
    };

    Future<void> create() async {
      final id = await showCreateListDialog(context);
      if (id != null && context.mounted) context.push('/lists/$id');
    }

    Widget group(String title, List<TodoList> lists, {required bool mine}) =>
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(title),
            const SizedBox(height: AppSpacing.sm),
            ListGroup(
              indent: 56,
              children: [
                for (final list in lists)
                  ListTile(
                    leading: Icon(Icons.checklist,
                        color: Theme.of(context).colorScheme.primary),
                    title: Text(list.title),
                    subtitle: Text(mine
                        ? rooms[list.roomId] == null
                            ? 'Only me'
                            : 'Shared with ${rooms[list.roomId]}'
                        : '${list.ownerName} · ${rooms[list.roomId] ?? ''} · '
                            '${list.accessOf(uid).label}'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/lists/${list.id}'),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
        );

    return Scaffold(
      appBar: AppBar(title: const Text('Lists')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'new-list',
        onPressed: create,
        icon: const Icon(Icons.add),
        label: const Text('New list'),
      ),
      body: AsyncValueView<ListGroups>(
        value: ref.watch(listGroupsProvider),
        data: (groups) => groups.mine.isEmpty && groups.shared.isEmpty
            ? const EmptyState(
                icon: Icons.checklist,
                title: 'No lists yet',
                message: 'Make a shopping or to-do list, and share it with a '
                    'room if you like.',
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md, AppSpacing.md, AppSpacing.md, 96),
                children: [
                  if (groups.mine.isNotEmpty)
                    group('My lists', groups.mine, mine: true),
                  if (groups.shared.isNotEmpty)
                    group('Shared with me', groups.shared, mine: false),
                ],
              ),
      ),
    );
  }
}
