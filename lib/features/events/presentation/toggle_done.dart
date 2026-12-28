import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failure.dart';
import '../../../shared/widgets/widgets.dart';
import '../domain/event.dart';
import 'events_providers.dart';

/// Flips it, unless [done] says which way; a repeating task changes one time.
Future<void> toggleDone(
  BuildContext context,
  WidgetRef ref,
  Event event, {
  bool? done,
}) async {
  final target = done ?? !event.isDone;
  final toast = AppToast.of(context);
  final completion = ref.read(taskCompletionProvider);
  try {
    final once = await completion.setDone(event, target);
    toast.show(!target
        ? (event.isSeries && event.isDone
            ? 'Repeating again'
            : 'Marked as not done')
        : once != null
            ? 'Done for this time. It will remind you next time.'
            : event.isUndated
                ? 'Done'
                : 'Done. It will not remind you.');
  } on Object catch (e) {
    toast.show(failureMessage(e));
  }
}
