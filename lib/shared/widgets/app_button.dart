import 'package:flutter/material.dart';

import 'app_loader.dart';

/// `danger` is a red outline, for leaving and signing out.
enum AppButtonVariant { primary, secondary, danger, text }

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.variant = AppButtonVariant.primary,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final AppButtonVariant variant;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !isLoading;
    final callback = enabled ? onPressed : null;
    final child = isLoading
        // In the button's own text colour.
        ? Builder(
            builder: (context) => AppLoader(
              size: 20,
              color: DefaultTextStyle.of(context).style.color,
            ),
          )
        : Text(label);

    final button = switch (variant) {
      AppButtonVariant.primary => icon == null || isLoading
          ? FilledButton(onPressed: callback, child: child)
          : FilledButton.icon(
              onPressed: callback, icon: Icon(icon), label: child),
      AppButtonVariant.secondary => icon == null || isLoading
          ? OutlinedButton(onPressed: callback, child: child)
          : OutlinedButton.icon(
              onPressed: callback, icon: Icon(icon), label: child),
      AppButtonVariant.danger => OutlinedButton.icon(
          onPressed: callback,
          style: OutlinedButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.error,
            side: BorderSide(color: Theme.of(context).colorScheme.error),
          ),
          icon: icon == null || isLoading ? null : Icon(icon),
          label: child),
      AppButtonVariant.text => TextButton(onPressed: callback, child: child),
    };
    // Primary and secondary buttons fill the width they are given.
    return variant == AppButtonVariant.text
        ? button
        : SizedBox(width: double.infinity, child: button);
  }
}
