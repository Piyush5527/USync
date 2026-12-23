import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../domain/reminder_scheduler.dart';

final fullScreenAlarmsProvider =
    NotifierProvider<FullScreenAlarms, bool>(FullScreenAlarms.new);

class FullScreenAlarms extends Notifier<bool> {
  @override
  bool build() => ref.watch(alarmPreferenceProvider).fullScreenAlarms;

  Future<void> set(bool on) async {
    state = on;
    await ref.read(alarmPreferenceProvider).setFullScreenAlarms(on);
  }
}

final reminderPermissionsProvider =
    FutureProvider.autoDispose<ReminderPermissions>(
  (ref) => ref.watch(reminderSchedulerProvider).permissions(),
);
