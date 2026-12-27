import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/errors/failure.dart';
import '../../../shared/widgets/widgets.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../calendar_sync/presentation/calendar_sync_providers.dart';

/// Warns, deletes the account on the server, then clears this phone.
Future<void> deleteAccount(BuildContext context, WidgetRef ref) async {
  final confirmed = await showConfirmDialog(
    context,
    title: 'Delete your account?',
    message: 'This cannot be undone.\n\n'
        '• Your events, tasks and occasions are deleted.\n'
        '• Your messages are deleted from every room.\n'
        '• Your to-do lists, and items you added to others, are deleted.\n'
        '• Rooms you host pass to the longest-standing member.\n'
        '• Events already in Google Calendar stay there.',
    confirmLabel: 'Delete',
  );
  if (!confirmed || !context.mounted) return;

  final toast = AppToast.of(context);
  final navigator = Navigator.of(context, rootNavigator: true);
  // Read everything now: this screen is gone once the user is signed out.
  final uid = ref.read(currentUserProvider)?.uid;
  final account = ref.read(accountServiceProvider);
  final calendar = ref.read(calendarSyncProvider.notifier);
  final calendarStore = ref.read(calendarSyncStoreProvider);
  final codes = ref.read(inviteCodeStoreProvider);
  final push = ref.read(pushServiceProvider);
  final auth = ref.read(authRepositoryProvider);
  final logger = ref.read(loggerProvider);

  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          children: [
            AppLoader(size: 40),
            SizedBox(width: 24),
            Expanded(child: Text('Deleting your account…')),
          ],
        ),
      ),
    ),
  );

  try {
    await account.deleteAccount();
  } on Object catch (e) {
    navigator.pop();
    toast.show(failureMessage(e));
    return;
  }

  // The account is gone: nothing below may stop the sign-out.
  Future<void> tidy(Future<void> Function() step) async {
    try {
      await step();
    } on Object catch (e) {
      logger.info('account.cleanup_failed:${e.runtimeType}');
    }
  }

  await tidy(calendar.disconnect);
  await tidy(() async {
    if (uid != null) await calendarStore.clear(uid);
  });
  await tidy(codes.clear);
  await tidy(push.unregister);
  navigator.pop();
  await tidy(auth.signOut);
  toast.show('Your account was deleted');
}
