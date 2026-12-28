import 'package:flutter/material.dart';

import '../../app/theme/app_spacing.dart';
import 'app_loader.dart';

/// Cancel, a title and Save along the top of a bottom sheet.
class SheetHeader extends StatelessWidget {
  const SheetHeader({
    super.key,
    required this.title,
    required this.onSave,
    this.isLoading = false,
  });

  final String title;

  /// Null greys Save out.
  final VoidCallback? onSave;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Row(
        children: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          if (isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: AppLoader(size: 24),
            )
          else
            TextButton(onPressed: onSave, child: const Text('Save')),
        ],
      ),
    );
  }
}
