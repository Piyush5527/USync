import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failure.dart';
import '../../../shared/widgets/widgets.dart';
import '../domain/event.dart';
import 'events_providers.dart';

Future<void> toggleDone(
    BuildContext context, WidgetRef ref, Event event) async {
  final toast = AppToast.of(context);
  final completion = ref.read(taskCompletionProvider);
  try {
    await completion.setDone(event, !event.isDone);
    toast.show(
        event.isDone ? 'Marked as not done' : 'Done. It will not remind you.');
  } on Object catch (e) {
    toast.show(failureMessage(e));
  }
}
