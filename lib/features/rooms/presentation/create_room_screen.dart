import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/failure.dart';
import '../../../shared/widgets/widgets.dart';
import '../domain/room_name.dart';
import 'rooms_providers.dart';

class CreateRoomScreen extends ConsumerStatefulWidget {
  const CreateRoomScreen({super.key});

  @override
  ConsumerState<CreateRoomScreen> createState() => _CreateRoomScreenState();
}

class _CreateRoomScreenState extends ConsumerState<CreateRoomScreen> {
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
    if (id != null && mounted) context.pushReplacement('/rooms/$id');
  }

  @override
  Widget build(BuildContext context) {
    final command = ref.watch(roomCommandsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Create room')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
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
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              label: 'Create room',
              isLoading: command.isLoading,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
