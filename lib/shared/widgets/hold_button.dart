import 'package:flutter/material.dart';

/// Runs [onConfirmed] only after being pressed and held for [duration].
class HoldButton extends StatefulWidget {
  const HoldButton({
    super.key,
    required this.label,
    required this.onConfirmed,
    this.duration = const Duration(seconds: 2),
  });

  final String label;
  final VoidCallback onConfirmed;
  final Duration duration;

  @override
  State<HoldButton> createState() => _HoldButtonState();
}

class _HoldButtonState extends State<HoldButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _progress =
      AnimationController(vsync: this, duration: widget.duration)
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed) widget.onConfirmed();
        });

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  void _release() {
    if (!_progress.isCompleted) _progress.reset();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: widget.label,
      // Screen readers confirm with their own long-press gesture.
      onLongPress: widget.onConfirmed,
      child: GestureDetector(
        onTapDown: (_) => _progress.forward(from: 0),
        onTapUp: (_) => _release(),
        onTapCancel: _release,
        child: SizedBox.square(
          dimension: 168,
          child: AnimatedBuilder(
            animation: _progress,
            builder: (_, __) => Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(
                  value: _progress.value,
                  strokeWidth: 10,
                  backgroundColor: scheme.surfaceContainerHighest,
                ),
                Center(
                  child: Text(
                    widget.label,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
