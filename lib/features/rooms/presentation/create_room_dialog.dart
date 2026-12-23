import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/failure.dart';
import '../../../shared/widgets/widgets.dart';
import '../domain/room_name.dart';
import 'rooms_providers.dart';

/// Returns the new room's id, or null if closed.
Future<String?> showCreateRoomDialog(BuildContext context) =>
    showDialog<String>(
        context: context, builder: (_) => const _CreateRoomDialog());

class _CreateRoomDialog extends ConsumerStatefulWidget {
  const _CreateRoomDialog();

  @override
  ConsumerState<_CreateRoomDialog> createState() => _CreateRoomDialogState();
}

class _CreateRoomDialogState extends ConsumerState<_CreateRoomDialog> {
  final _name = TextEditingController();
  String? _nameError;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final error = validateRoomName(_name.text);
    setState(() => _nameError = switch (error) {
          RoomNameError.required => 'Enter a room name.',
          RoomNameError.tooLong =>
            'Keep the name under $maxRoomNameLength characters.',
          null => null,
        });
    if (error != null) return;

    final id = await ref
        .read(roomCommandsProvider.notifier)
        .run((actions) => actions.createRoom(_name.text.trim()));
    if (id != null && mounted) Navigator.of(context).pop(id);
  }

  @override
  Widget build(BuildContext context) {
    final command = ref.watch(roomCommandsProvider);
    return AlertDialog(
      scrollable: true,
      title: const Text('Create room'),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _name,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: 'Room name',
                errorText: _nameError,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            const InfoBanner(
              message: 'You become the host. A room holds up to 6 people, and '
                  'you choose who joins by sharing an invitation code.',
            ),
            if (command.hasError) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                failureMessage(command.error!),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: 'Create',
              isLoading: command.isLoading,
              onPressed: _submit,
            ),
            AppButton(
              label: 'Cancel',
              variant: AppButtonVariant.text,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}
