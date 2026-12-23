import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../shared/widgets/widgets.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../reminders/presentation/reminder_settings_section.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final zone = ref.watch(timeZoneServiceProvider).deviceZoneId;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          const SectionHeader('Account'),
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            child: Row(
              children: [
                UserAvatar(
                  name: user?.displayName ?? '',
                  photoUrl: user?.photoUrl,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user?.displayName ?? '',
                          style: theme.textTheme.titleMedium),
                      Text(user?.email ?? '',
                          style: theme.textTheme.bodyMedium),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          InfoBanner(icon: Icons.public, message: 'Device time zone: $zone'),
          const SizedBox(height: AppSpacing.lg),
          const ReminderSettingsSection(),
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            label: 'Sign out',
            icon: Icons.logout,
            variant: AppButtonVariant.secondary,
            onPressed: () => _confirmSignOut(context, ref),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Sign out?',
      message:
          'Your events stay on this device and return when you sign in again.',
      confirmLabel: 'Sign out',
    );
    if (confirmed) await ref.read(authRepositoryProvider).signOut();
  }
}
