import 'package:flutter/material.dart';

/// The USync symbol, tinted so it stays visible in dark mode.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 96});

  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/brand/logo_mark.png',
        width: size,
        height: size,
        color: Theme.of(context).colorScheme.primary,
        semanticLabel: 'USync logo',
      );
}
