import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/router.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../shared/widgets/widgets.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../calendar_sync/presentation/calendar_settings_section.dart';
import '../../photos/presentation/change_photo.dart';
import '../../photos/presentation/photo_providers.dart';
import '../../reminders/presentation/reminder_settings_section.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final zone = ref.watch(timeZoneServiceProvider).deviceZoneId;
    final theme = Theme.of(context);
    // Watched so that "Remove photo" knows whether there is one.
    ref.watch(hasUploadedPhotoProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      bottomNavigationBar: BottomAction(
        child: AppButton(
          label: 'Sign out',
          icon: Icons.logout,
          variant: AppButtonVariant.danger,
          onPressed: () => _confirmSignOut(context, ref),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          AppAccordion(
            title: 'My profile',
            icon: Icons.person_outline,
            children: [
              Row(
                children: [
                  EditableAvatar(
                    avatar: UserAvatar(
                      name: user?.displayName ?? '',
                      photoUrl: ref.watch(myPhotoProvider),
                      radius: 32,
                    ),
                    onEdit: () => changePhoto(
                      context,
                      ref,
                      canRemove: ref.read(hasUploadedPhotoProvider),
                      save: (photos, photo) => photos.setMyPhoto(photo),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.lg),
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
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          AppAccordion(
            title: 'Appearance',
            icon: Icons.palette_outlined,
            children: [
              Text('Theme', style: theme.textTheme.titleSmall),
              const SizedBox(height: AppSpacing.sm),
              SkinPicker(
                selected: ref.watch(skinProvider),
                onSelected: (skin) => ref.read(skinProvider.notifier).set(skin),
              ),
              const SizedBox(height: AppSpacing.md),
              Text('Light or dark', style: theme.textTheme.titleSmall),
              const SizedBox(height: AppSpacing.sm),
              SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(value: ThemeMode.system, label: Text('Phone')),
                  ButtonSegment(value: ThemeMode.light, label: Text('Light')),
                  ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
                ],
                selected: {ref.watch(themeModeProvider)},
                onSelectionChanged: (s) =>
                    ref.read(themeModeProvider.notifier).set(s.first),
              ),
              const SizedBox(height: AppSpacing.sm),
              const Text('Phone follows your phone setting.'),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          const AppAccordion(
            title: 'Reminders',
            icon: Icons.notifications_outlined,
            children: [ReminderSettingsSection()],
          ),
          const SizedBox(height: AppSpacing.sm),
          const AppAccordion(
            title: 'Google Calendar',
            icon: Icons.sync,
            children: [CalendarSettingsSection()],
          ),
          const SizedBox(height: AppSpacing.sm),
          AppAccordion(
            title: 'Date and time',
            icon: Icons.public,
            children: [Text('Device time zone: $zone')],
          ),
          const SizedBox(height: AppSpacing.sm),
          Card(
            child: ListTile(
              leading:
                  Icon(Icons.info_outline, color: theme.colorScheme.primary),
              title: const Text('About USync'),
              subtitle: const Text('Privacy, terms and account'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push(AppRoutes.about),
            ),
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
    if (!confirmed) return;
    final auth = ref.read(authRepositoryProvider);
    // While still signed in, so this device stops receiving messages.
    await ref.read(pushServiceProvider).unregister();
    await ref.read(inviteCodeStoreProvider).clear();
    await auth.signOut();
  }
}
