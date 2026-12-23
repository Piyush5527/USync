import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/reminders/presentation/reminder_sync.dart';
import 'providers.dart';
import 'router.dart';
import 'theme/app_theme.dart';

class UsyncApp extends ConsumerWidget {
  const UsyncApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'USync',
      theme: AppTheme.light(font: ref.watch(fontProvider)),
      darkTheme: AppTheme.dark(font: ref.watch(fontProvider)),
      routerConfig: ref.watch(routerProvider),
      builder: (_, child) => ReminderSync(child: child!),
    );
  }
}
