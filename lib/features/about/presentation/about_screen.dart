import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/config/app_info.dart';
import '../../../shared/widgets/widgets.dart';
import 'about_providers.dart';
import 'delete_account.dart';

class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final version = ref.watch(appVersionProvider).valueOrNull;
    const developer = AppInfo.developerName;
    const email = AppInfo.contactEmail;

    Future<void> open(Uri uri) async {
      final toast = AppToast.of(context);
      var opened = false;
      try {
        opened = await ref.read(linkOpenerProvider)(uri);
      } on Object {
        opened = false;
      }
      if (!opened) toast.show('Could not open it on this phone');
    }

    return Scaffold(
      appBar: AppBar(title: const Text('About')),
      bottomNavigationBar: BottomAction(
        child: AppButton(
          label: 'Delete account',
          icon: Icons.delete_forever_outlined,
          variant: AppButtonVariant.danger,
          onPressed: () => deleteAccount(context, ref),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          const Center(child: AppLogo(size: 72)),
          const SizedBox(height: AppSpacing.sm),
          Text('USync',
              style: theme.textTheme.headlineSmall,
              textAlign: TextAlign.center),
          const Text(
            'Events, reminders and messages for the people close to you.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            [
              if (version != null) 'Version $version',
              if (developer.isNotEmpty) 'Made by $developer',
            ].join('\n'),
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.lg),
          ListGroup(
            indent: 56,
            children: [
              ListTile(
                leading: const Icon(Icons.mail_outline),
                title: const Text('Contact us'),
                subtitle: const Text(email == '' ? 'Not set yet' : email),
                onTap: email == ''
                    ? null
                    : () => open(Uri(scheme: 'mailto', path: email)),
              ),
              ListTile(
                leading: const Icon(Icons.privacy_tip_outlined),
                title: const Text('Privacy policy'),
                trailing: const Icon(Icons.open_in_new),
                onTap: () => open(AppInfo.privacyUrl),
              ),
              ListTile(
                leading: const Icon(Icons.description_outlined),
                title: const Text('Terms of use'),
                trailing: const Icon(Icons.open_in_new),
                onTap: () => open(AppInfo.termsUrl),
              ),
              ListTile(
                leading: const Icon(Icons.code),
                title: const Text('Open-source licences'),
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: 'USync',
                  applicationVersion: version,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
