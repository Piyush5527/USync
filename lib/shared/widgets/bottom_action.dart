import 'package:flutter/material.dart';

import '../../app/theme/app_spacing.dart';

/// Keeps an action at the bottom of a screen, for `bottomNavigationBar`.
class BottomAction extends StatelessWidget {
  const BottomAction({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: child,
        ),
      );
}
