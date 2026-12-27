import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'u_mark.dart';

/// The app's loading animation: the U draws itself while the dot hops. Still
/// when the phone asks for reduced motion.
class AppLoader extends StatefulWidget {
  const AppLoader({super.key, this.size = 56, this.color});

  final double size;
  final Color? color;

  @override
  State<AppLoader> createState() => _AppLoaderState();
}

class _AppLoaderState extends State<AppLoader>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? Theme.of(context).colorScheme.primary;
    final still = MediaQuery.disableAnimationsOf(context);
    const ease = Curves.easeInOut;
    return Semantics(
      label: 'Loading',
      child: SizedBox.square(
        dimension: widget.size,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (_, __) {
            final t = _controller.value;
            return CustomPaint(
              painter: UMarkPainter(
                color: color,
                dotColor: color.withValues(alpha: 0.7),
                track: color.withValues(alpha: 0.18),
                from: still ? 0 : ease.transform(((t - 0.4) / 0.6).clamp(0, 1)),
                to: still ? 1 : ease.transform((t / 0.6).clamp(0, 1)),
                dotLift: still ? 0 : 0.14 * math.sin(2 * math.pi * t).abs(),
              ),
            );
          },
        ),
      ),
    );
  }
}
