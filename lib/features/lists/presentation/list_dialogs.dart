import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/failure.dart';
import '../../../shared/widgets/widgets.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../rooms/domain/room.dart';
import '../../rooms/presentation/rooms_providers.dart';
import '../domain/todo.dart';

/// Returns the new list's id, or null if closed.
Future<String?> showCreateListDialog(BuildContext context) =>
    showDialog<String>(context: context, builder: (_) => const _ListDialog());

/// Renames [list] or changes who it is shared with. Owner only.
Future<void> showShareListDialog(BuildContext context, TodoList list) =>
    showDialog<String>(context: context, builder: (_) => _ListDialog(list));

class _ListDialog extends ConsumerStatefulWidget {
  const _ListDialog([this.list]);

  final TodoList? list;

  @override
  ConsumerState<_ListDialog> createState() => _ListDialogState();
}

class _ListDialogState extends ConsumerState<_ListDialog> {
  late final _title = TextEditingController(text: widget.list?.title);
  late String? _roomId = widget.list?.roomId;
  late ListAccess _default = widget.list?.defaultAccess ?? ListAccess.view;
  late final _access = {...?widget.list?.access};
  String? _error;
  var _saving = false;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final title = _title.text.trim();
    final user = ref.read(currentUserProvider);
    if (title.isEmpty || title.length > maxListTitleLength) {
      setState(() => _error = title.isEmpty
          ? 'Enter a name.'
          : 'Keep the name under $maxListTitleLength characters.');
      return;
    }
    if (user == null) return;
    setState(() {
      _error = null;
      _saving = true;
    });
    final now = ref.read(clockProvider).now().toUtc();
    final old = widget.list;
    final base = old?.renamed(title, now) ??
        TodoList(
          id: ref.read(idGeneratorProvider).next(),
          title: title,
          ownerUid: user.uid,
          ownerName: user.displayName,
          createdAt: now,
          updatedAt: now,
        );
    // A room the owner has since left counts as not shared.
    final rooms = ref.read(myRoomsProvider).valueOrNull;
    final left = rooms != null && !rooms.any((r) => r.roomId == _roomId);
    try {
      await ref.read(todoRepositoryProvider).saveList(base.shared(
            roomId: left ? null : _roomId,
            defaultAccess: _default,
            access: _access,
            at: now,
          ));
      if (mounted) Navigator.of(context).pop(base.id);
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = failureMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(currentUserProvider)?.uid;
    final rooms =
        ref.watch(myRoomsProvider).valueOrNull ?? const <RoomMembership>[];
    // A room the owner has since left counts as not shared.
    final roomId = rooms.any((r) => r.roomId == _roomId) ? _roomId : null;
    final members = roomId == null
        ? const <RoomMember>[]
        : ref.watch(roomMembersProvider(roomId)).valueOrNull ??
            const <RoomMember>[];
    final others = [
      for (final m in members)
        if (m.uid != uid) m,
    ];

    return AlertDialog(
      scrollable: true,
      title: Text(widget.list == null ? 'New list' : 'List settings'),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _title,
              autofocus: widget.list == null,
              textCapitalization: TextCapitalization.sentences,
              decoration:
                  InputDecoration(labelText: 'List name', errorText: _error),
            ),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<String?>(
              key: ValueKey(rooms.length),
              initialValue: roomId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Share with'),
              items: [
                const DropdownMenuItem(child: Text('Only me')),
                for (final room in rooms)
                  DropdownMenuItem(value: room.roomId, child: Text(room.name)),
              ],
              onChanged: (v) => setState(() {
                _roomId = v;
                _access.clear();
              }),
            ),
            if (roomId != null) ...[
              const SizedBox(height: AppSpacing.md),
              Text('Room members can',
                  style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: AppSpacing.sm),
              SegmentedButton<ListAccess>(
                segments: [
                  for (final a in ListAccess.values)
                    ButtonSegment(value: a, label: Text(a.label)),
                ],
                selected: {_default},
                onSelectionChanged: (s) => setState(() {
                  _default = s.first;
                  _access.clear();
                }),
              ),
              for (final member in others)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(member.displayName),
                  subtitle: Text((_access[member.uid] ?? _default).label),
                  value: (_access[member.uid] ?? _default) == ListAccess.edit,
                  onChanged: (edit) => setState(() => _access[member.uid] =
                      edit ? ListAccess.edit : ListAccess.view),
                ),
            ],
            const SizedBox(height: AppSpacing.md),
            DialogActions(
              confirmLabel: widget.list == null ? 'Create' : 'Save',
              isLoading: _saving,
              onConfirm: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
