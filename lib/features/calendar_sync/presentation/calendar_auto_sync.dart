import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import 'calendar_sync_providers.dart';

/// Syncs when the app is opened.
class CalendarAutoSync extends ConsumerStatefulWidget {
  const CalendarAutoSync({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<CalendarAutoSync> createState() => _CalendarAutoSyncState();
}

class _CalendarAutoSyncState extends ConsumerState<CalendarAutoSync>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _sync();
  }

  void _sync() => Future.microtask(() {
        if (mounted) ref.read(calendarSyncProvider.notifier).syncIfStale();
      });

  @override
  Widget build(BuildContext context) {
    ref.listen(authStateProvider, (_, auth) {
      if (auth.valueOrNull != null) _sync();
    });
    return widget.child;
  }
}
