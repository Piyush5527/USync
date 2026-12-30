import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../shared/widgets/widgets.dart';
import 'reminder_providers.dart';

class ReminderSettingsSection extends ConsumerWidget {
  const ReminderSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final permissions = ref.watch(reminderPermissionsProvider).valueOrNull;
    final scheduler = ref.watch(reminderSchedulerProvider);

    Future<void> request(Future<void> Function() ask) async {
      await ask();
      ref.invalidate(reminderPermissionsProvider);
    }

    Widget row(String title, String reason, bool allowed,
            Future<void> Function() ask) =>
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(title),
          subtitle: Text(reason),
          trailing: allowed
              ? const AppBadge(label: 'Allowed', icon: Icons.check)
              : TextButton(
                  onPressed: () => request(ask),
                  child: const Text('Allow'),
                ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (permissions != null)
          Column(
            children: [
              row('Notifications', 'Lets USync remind you.',
                  permissions.notifications, () async {
                final toast = AppToast.of(context);
                await scheduler.requestNotifications();
                if (!(await scheduler.permissions()).notifications) {
                  toast.show('Still off. Turn them on in phone settings.');
                }
              }),
              row('On-time reminders', 'Without it reminders can be late.',
                  permissions.exactAlarms, scheduler.requestExactAlarms),
              row('Full-screen alarms', 'Shows Very high on a locked phone.',
                  permissions.fullScreen, scheduler.requestFullScreen),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Very High alarms'),
                subtitle: const Text('When off, Very High reminds like High.'),
                value: ref.watch(fullScreenAlarmsProvider),
                onChanged: (on) =>
                    ref.read(fullScreenAlarmsProvider.notifier).set(on),
              ),
            ],
          ),
        const SizedBox(height: AppSpacing.sm),
        const InfoBanner(
          icon: Icons.battery_alert_outlined,
          message: 'Silent mode, Do Not Disturb and battery saving can mute '
              'or delay reminders. On Xiaomi, Redmi and some other phones, '
              'also turn on Autostart for USync and set its battery saver to '
              '"No restrictions".',
        ),
        const SizedBox(height: AppSpacing.sm),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.notification_add_outlined),
          title: const Text('Send a test reminder'),
          subtitle: const Text('One now and one in a minute.'),
          onTap: () async {
            final toast = AppToast.of(context);
            try {
              if (!(await scheduler.permissions()).notifications) {
                toast.show('Notifications are off. Tap Allow above first.');
                return;
              }
              final off = await scheduler.sendTest();
              toast.show(off.isEmpty
                  ? 'Sent. The second one arrives in a minute.'
                  : 'Turned off in phone settings: ${off.join(', ')}.');
            } on Object {
              toast.show('This phone did not accept the test reminder.');
            }
          },
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.settings_applications_outlined),
          title: const Text('Open phone settings for USync'),
          onTap: scheduler.openAppSettings,
        ),
      ],
    );
  }
}
