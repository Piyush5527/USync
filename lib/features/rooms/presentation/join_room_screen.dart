import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/failure.dart';
import '../../../shared/widgets/widgets.dart';
import '../domain/room.dart';
import 'rooms_providers.dart';

class JoinRoomScreen extends ConsumerStatefulWidget {
  const JoinRoomScreen({super.key});

  @override
  ConsumerState<JoinRoomScreen> createState() => _JoinRoomScreenState();
}

class _JoinRoomScreenState extends ConsumerState<JoinRoomScreen> {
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
    if (id != null && mounted) context.pushReplacement('/rooms/$id');
  }

  @override
  Widget build(BuildContext context) {
    final command = ref.watch(roomCommandsProvider);
    final preview = _preview;

    return Scaffold(
      appBar: AppBar(title: const Text('Join a room')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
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
                  onPressed: () =>
                      context.pushReplacement('/rooms/${preview.roomId}'),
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
