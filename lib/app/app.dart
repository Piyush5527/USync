import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/calendar_sync/presentation/calendar_auto_sync.dart';
import '../features/home_widget/presentation/home_widget_sync.dart';
import '../features/reminders/presentation/reminder_sync.dart';
import 'providers.dart';
import 'router.dart';
import 'theme/app_theme.dart';

class UsyncApp extends ConsumerWidget {
  const UsyncApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final skin = ref.watch(skinProvider);
    final font = ref.watch(fontProvider);
    return MaterialApp.router(
      title: 'USync',
      theme: AppTheme.light(skin: skin, font: font),
      darkTheme: AppTheme.dark(skin: skin, font: font),
      themeMode: ref.watch(themeModeProvider),
      routerConfig: ref.watch(routerProvider),
      builder: (_, child) => CalendarAutoSync(
        child: ReminderSync(child: HomeWidgetSync(child: child!)),
      ),
    );
  }
}
