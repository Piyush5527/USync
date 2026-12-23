import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/failure.dart';
import '../../../shared/widgets/widgets.dart';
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

  Future<void> _check() async {
    final token = _token.text.trim();
    if (token.isEmpty) {
      setState(() => _tokenError = 'Paste the invitation code.');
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
        .run((actions) => actions.joinRoom(_token.text.trim()));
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
            TextField(
              controller: _token,
              autocorrect: false,
              enableSuggestions: false,
              minLines: 1,
              maxLines: 3,
              onChanged: (_) => setState(() => _preview = null),
              decoration: InputDecoration(
                labelText: 'Invitation code',
                errorText: _tokenError,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: 'Check code',
              variant: AppButtonVariant.secondary,
              isLoading: command.isLoading && preview == null,
              onPressed: _check,
            ),
            if (command.hasError) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                failureMessage(command.error!),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            if (preview != null) ...[
              const SizedBox(height: AppSpacing.lg),
              _PreviewCard(preview: preview),
              const SizedBox(height: AppSpacing.md),
              if (preview.alreadyMember)
                AppButton(
                  label: 'Open room',
                  onPressed: () => Navigator.of(context).pop(preview.roomId),
                )
              else if (preview.isFull)
                const InfoBanner(
                  icon: Icons.block,
                  message: 'This room already has 6 members.',
                )
              else
                AppButton(
                  label: 'Join room',
                  isLoading: command.isLoading,
                  onPressed: _join,
                ),
            ],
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
