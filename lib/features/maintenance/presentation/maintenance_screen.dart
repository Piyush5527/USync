import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../shared/widgets/widgets.dart';

class MaintenanceScreen extends ConsumerWidget {
  const MaintenanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final message = ref.watch(maintenanceProvider).message;
    return Scaffold(
      body: SafeArea(
        child: EmptyState(
          icon: Icons.construction,
          title: 'Down for maintenance',
          message: '${message.isEmpty ? 'Please try again later.' : message}'
              '\n\nReminders already set on this phone still ring.',
          actionLabel: 'Try again',
          onAction: () => ref.read(maintenanceServiceProvider).refresh(),
        ),
      ),
    );
  }
}
