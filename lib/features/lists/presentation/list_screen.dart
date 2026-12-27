import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/failure.dart';
import '../../../shared/widgets/widgets.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/todo.dart';
import 'list_dialogs.dart';
import 'lists_providers.dart';

/// One checklist. Changes by others appear as they are made.
class TodoListScreen extends ConsumerStatefulWidget {
  const TodoListScreen({super.key, required this.listId});

  final String listId;

  @override
  ConsumerState<TodoListScreen> createState() => _TodoListScreenState();
}

class _TodoListScreenState extends ConsumerState<TodoListScreen> {
  final _new = TextEditingController();

  @override
  void dispose() {
    _new.dispose();
    super.dispose();
  }

  Future<bool> _try(Future<void> Function() change) async {
    final toast = AppToast.of(context);
    try {
      await change();
      return true;
    } on Object catch (e) {
      toast.show(failureMessage(e));
      return false;
    }
  }

  Future<void> _add() async {
    final text = _new.text.trim();
    final uid = ref.read(currentUserProvider)?.uid;
    if (text.isEmpty || uid == null) return;
    final now = ref.read(clockProvider).now().toUtc();
    final item = TodoItem(
      id: ref.read(idGeneratorProvider).next(),
      text: text,
      done: false,
      createdBy: uid,
      createdAt: now,
      updatedAt: now,
    );
    _new.clear();
    final repository = ref.read(todoRepositoryProvider);
    if (!await _try(() => repository.saveItem(widget.listId, item))) {
      // Keep what was typed.
      if (mounted && _new.text.isEmpty) _new.text = text;
    }
  }

  Future<void> _delete(TodoList list) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete "${list.title}"?',
      message: 'It is removed for everyone it is shared with.',
      confirmLabel: 'Delete',
    );
    if (!confirmed || !mounted) return;
    final repository = ref.read(todoRepositoryProvider);
    final navigator = Navigator.of(context);
    if (await _try(() => repository.deleteList(list.id))) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(todoListProvider(widget.listId));
    final list = value.valueOrNull;
    final uid = ref.watch(currentUserProvider)?.uid ?? '';
    final isOwner = list?.ownerUid == uid;
    final canEdit = list?.accessOf(uid) == ListAccess.edit;

    return Scaffold(
      appBar: AppBar(
        title: Text(list?.title ?? 'List'),
        actions: [
          if (list != null && isOwner) ...[
            IconButton(
              tooltip: 'List settings and sharing',
              icon: const Icon(Icons.group_add_outlined),
              onPressed: () => showShareListDialog(context, list),
            ),
            IconButton(
              tooltip: 'Delete list',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _delete(list),
            ),
          ],
        ],
      ),
      body: SafeArea(
        child: AsyncValueView<TodoList?>(
          value: value,
          onRetry: () => ref.invalidate(todoListProvider(widget.listId)),
          data: (list) => list == null
              ? const EmptyState(
                  icon: Icons.search_off,
                  title: 'List not available',
                  message: 'It was deleted, or is no longer shared with you.',
                )
              : Column(
                  children: [
                    if (!canEdit)
                      const Padding(
                        padding: EdgeInsets.all(AppSpacing.md),
                        child: InfoBanner(
                          icon: Icons.visibility_outlined,
                          message: 'View only. The owner decides who can edit.',
                        ),
                      ),
                    Expanded(child: _items(canEdit)),
                    if (canEdit)
                      Padding(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        child: TextField(
                          controller: _new,
                          maxLength: maxItemLength,
                          textCapitalization: TextCapitalization.sentences,
                          textInputAction: TextInputAction.done,
                          // Keeps the keyboard open for the next item.
                          onEditingComplete: _add,
                          decoration: InputDecoration(
                            hintText: 'Add an item',
                            counterText: '',
                            suffixIcon: IconButton(
                              tooltip: 'Add',
                              icon: const Icon(Icons.add),
                              onPressed: _add,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _items(bool canEdit) => AsyncValueView<List<TodoItem>>(
        value: ref.watch(todoItemsProvider(widget.listId)),
        onRetry: () => ref.invalidate(todoItemsProvider(widget.listId)),
        data: (items) {
          if (items.isEmpty) {
            return const EmptyState(
              icon: Icons.checklist,
              title: 'Nothing on this list',
            );
          }
          // Ticked items sink to the bottom.
          final sorted = [
            ...items.where((i) => !i.done),
            ...items.where((i) => i.done),
          ];
          final theme = Theme.of(context);
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              ListGroup(
                indent: 56,
                children: [
                  for (final item in sorted)
                    CheckboxListTile(
                      key: ValueKey(item.id),
                      controlAffinity: ListTileControlAffinity.leading,
                      value: item.done,
                      title: Text(
                        item.text,
                        style: item.done
                            ? theme.textTheme.bodyLarge?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                                decoration: TextDecoration.lineThrough)
                            : theme.textTheme.bodyLarge,
                      ),
                      onChanged: !canEdit
                          ? null
                          : (done) => _try(() => ref
                              .read(todoRepositoryProvider)
                              .saveItem(
                                  widget.listId,
                                  item.copyWith(
                                      done: done,
                                      at: ref
                                          .read(clockProvider)
                                          .now()
                                          .toUtc()))),
                      secondary: !canEdit
                          ? null
                          : IconButton(
                              tooltip: 'Remove ${item.text}',
                              icon: const Icon(Icons.close),
                              onPressed: () => _try(() => ref
                                  .read(todoRepositoryProvider)
                                  .deleteItem(widget.listId, item.id)),
                            ),
                    ),
                ],
              ),
            ],
          );
        },
      );
}
