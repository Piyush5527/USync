import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../shared/widgets/widgets.dart';
import '../../events/domain/event.dart';
import '../domain/reminder.dart';

/// Explains, then asks. Called when a reminder is first needed.
Future<void> ensureReminderPermissions(
  BuildContext context,
  WidgetRef ref,
  EventPriority? priority,
) async {
  final scheduler = ref.read(reminderSchedulerProvider);
  var permissions = await scheduler.permissions();

  if (!permissions.notifications && context.mounted) {
    final allow = await showConfirmDialog(
      context,
      title: 'Allow reminders?',
      message: 'USync needs permission to send notifications, or you will '
          'not be reminded about this.',
      confirmLabel: 'Continue',
    );
    if (!allow) return;
    await scheduler.requestNotifications();
    permissions = await scheduler.permissions();
    if (!permissions.notifications) {
      // Android may show no dialog at all after two refusals.
      if (context.mounted) {
        AppToast.of(context)
            .show('Notifications are off. Turn them on in phone settings.');
      }
      return;
    }
  }

  final urgent = repeatsFor(priority) || priority == EventPriority.veryHigh;
  if (urgent && !permissions.exactAlarms && context.mounted) {
    final allow = await showConfirmDialog(
      context,
      title: 'Allow exact timing?',
      message: 'To remind you on time, USync needs "Alarms & reminders" '
          'access. Without it reminders can arrive late.',
      confirmLabel: 'Open settings',
    );
    if (allow) await scheduler.requestExactAlarms();
  }

  if (priority == EventPriority.veryHigh &&
      !permissions.fullScreen &&
      context.mounted) {
    final allow = await showConfirmDialog(
      context,
      title: 'Allow full-screen alarms?',
      message: 'This lets a Very High reminder fill a locked screen. Without '
          'it you only get a notification. Silent mode and Do Not Disturb '
          'can still mute it.',
      confirmLabel: 'Open settings',
    );
    if (allow) await scheduler.requestFullScreen();
  }
}
