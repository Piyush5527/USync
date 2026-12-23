import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../app/theme/app_spacing.dart';

/// Scroll-wheel time picker in a bottom sheet. Null if closed without OK.
Future<TimeOfDay?> showWheelTimePicker(
  BuildContext context, {
  required TimeOfDay initialTime,
}) {
  var picked = initialTime;
  return showModalBottomSheet<TimeOfDay>(
    context: context,
    useRootNavigator: true,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Choose time', style: Theme.of(context).textTheme.titleMedium),
            SizedBox(
              height: 200,
              child: CupertinoDatePicker(
                mode: CupertinoDatePickerMode.time,
                use24hFormat: MediaQuery.alwaysUse24HourFormatOf(context),
                initialDateTime:
                    DateTime(2000, 1, 1, initialTime.hour, initialTime.minute),
                onDateTimeChanged: (value) =>
                    picked = TimeOfDay.fromDateTime(value),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(picked),
                  child: const Text('OK'),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
