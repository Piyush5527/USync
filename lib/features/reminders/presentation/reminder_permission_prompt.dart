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
    if (!permissions.notifications) return;
  }

  if (repeatsFor(priority) && !permissions.exactAlarms && context.mounted) {
    final allow = await showConfirmDialog(
      context,
      title: 'Allow exact timing?',
      message: 'To repeat every 2 minutes, USync needs "Alarms & reminders" '
          'access. Without it reminders can arrive late.',
      confirmLabel: 'Open settings',
    );
    if (allow) await scheduler.requestExactAlarms();
  }
}
