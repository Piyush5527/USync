import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../domain/reminder_scheduler.dart';

final reminderPermissionsProvider =
    FutureProvider.autoDispose<ReminderPermissions>(
  (ref) => ref.watch(reminderSchedulerProvider).permissions(),
);
