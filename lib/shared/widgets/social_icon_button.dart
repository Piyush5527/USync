import 'package:flutter/material.dart';

/// Round button for a sign-in provider, shown as its initial letter.
class SocialIconButton extends StatelessWidget {
  const SocialIconButton({
    super.key,
    required this.letter,
    required this.tooltip,
    required this.onPressed,
  });

  final String letter;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton.outlined(
      tooltip: tooltip,
      onPressed: onPressed,
      iconSize: 28,
      padding: const EdgeInsets.all(12),
      icon: SizedBox.square(
        dimension: 28,
        child: Center(
          child: Text(letter,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold)),
        ),
      ),
    );
  }
}
