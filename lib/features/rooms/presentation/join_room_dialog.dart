import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/failure.dart';
import '../../../shared/widgets/widgets.dart';
import '../domain/invite_code.dart';
import '../domain/room.dart';
import 'rooms_providers.dart';

/// Returns the id of the room to open, or null if closed.
Future<String?> showJoinRoomDialog(BuildContext context) => showDialog<String>(
    context: context, builder: (_) => const _JoinRoomDialog());

class _JoinRoomDialog extends ConsumerStatefulWidget {
  const _JoinRoomDialog();

  @override
  ConsumerState<_JoinRoomDialog> createState() => _JoinRoomDialogState();
}

class _JoinRoomDialogState extends ConsumerState<_JoinRoomDialog> {
  final _token = TextEditingController();
  InvitePreview? _preview;
  String? _tokenError;

  @override
  void dispose() {
    _token.dispose();
    super.dispose();
  }

  String get _code => normalizeInviteCode(_token.text);

  Future<void> _check() async {
    final token = _code;
    if (token.isEmpty) {
      setState(() => _tokenError = 'Enter the invitation code.');
      return;
    }
    setState(() => _tokenError = null);
    final preview = await ref
        .read(roomCommandsProvider.notifier)
        .run((actions) => actions.previewInvite(token));
    if (mounted) setState(() => _preview = preview);
  }

  Future<void> _join() async {
    final id = await ref
        .read(roomCommandsProvider.notifier)
        .run((actions) => actions.joinRoom(_code));
    if (id != null && mounted) Navigator.of(context).pop(id);
  }

  @override
  Widget build(BuildContext context) {
    final command = ref.watch(roomCommandsProvider);
    final preview = _preview;

    return AlertDialog(
      scrollable: true,
      title: const Text('Join a room'),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Once a code is found, the room takes the field's place.
            if (preview == null)
              TextField(
                controller: _token,
                autofocus: true,
                autocorrect: false,
                enableSuggestions: false,
                textCapitalization: TextCapitalization.characters,
                onSubmitted: (_) => _check(),
                decoration: InputDecoration(
                  labelText: 'Invitation code',
                  hintText: '$inviteCodeLength characters',
                  errorText: _tokenError,
                ),
              )
            else
              _PreviewCard(preview: preview),
            if (preview != null &&
                preview.isFull &&
                !preview.alreadyMember) ...[
              const SizedBox(height: AppSpacing.md),
              const InfoBanner(
                icon: Icons.block,
                message: 'This room already has 6 members.',
              ),
            ],
            if (command.hasError) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                failureMessage(command.error!),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            if (preview == null)
              DialogActions(
                confirmLabel: 'Check code',
                isLoading: command.isLoading,
                onConfirm: _check,
              )
            else if (preview.alreadyMember)
              DialogActions(
                confirmLabel: 'Open room',
                onConfirm: () => Navigator.of(context).pop(preview.roomId),
              )
            else
              DialogActions(
                confirmLabel: 'Join room',
                isLoading: command.isLoading,
                onConfirm: preview.isFull ? null : _join,
              ),
          ],
        ),
      ),
    );
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({required this.preview});

  final InvitePreview preview;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(preview.roomName, style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.xs),
          if (preview.hostName.isNotEmpty)
            Text('Hosted by ${preview.hostName}'),
          const SizedBox(height: AppSpacing.sm),
          AppBadge(
            label: '${preview.memberCount} of $maxRoomMembers members',
            icon: Icons.group_outlined,
          ),
        ],
      ),
    );
  }
}
