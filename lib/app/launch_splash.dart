import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../shared/widgets/u_mark.dart';
import 'theme/app_colors.dart';

/// The animated opening, shown once over the app while it settles. A tap skips
/// it, and a ringing alarm removes it at once.
class LaunchSplash extends StatefulWidget {
  const LaunchSplash({super.key, required this.router, required this.child});

  final GoRouter router;
  final Widget child;

  @override
  State<LaunchSplash> createState() => _LaunchSplashState();
}

class _LaunchSplashState extends State<LaunchSplash>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );
  var _done = false;
  var _started = false;

  @override
  void initState() {
    super.initState();
    widget.router.routerDelegate.addListener(_checkAlarm);
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) _finish();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _done = true;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    widget.router.routerDelegate.removeListener(_checkAlarm);
    _controller.dispose();
    super.dispose();
  }

  void _checkAlarm() {
    final path = widget.router.routerDelegate.currentConfiguration.uri.path;
    final top = widget.router.routerDelegate.currentConfiguration.lastOrNull;
    if (path.startsWith('/alarm') ||
        (top?.matchedLocation.startsWith('/alarm') ?? false)) {
      _finish();
    }
  }

  void _finish() {
    if (_done || !mounted) return;
    _controller.stop();
    setState(() => _done = true);
  }

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          if (!_done)
            AnimatedBuilder(
              animation: _controller,
              builder: (_, __) => _frame(context, _controller.value),
            ),
        ],
      );

  Widget _frame(BuildContext context, double t) {
    double part(double from, double to, [Curve curve = Curves.easeInOut]) =>
        curve.transform(((t - from) / (to - from)).clamp(0, 1));

    final drop = part(0.35, 0.7, Curves.bounceOut);
    final name = part(0.5, 0.75, Curves.easeOut);
    return Opacity(
      opacity: 1 - part(0.85, 1),
      child: GestureDetector(
        onTap: _finish,
        child: Material(
          color: AppColors.brand,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CustomPaint(
                size: const Size.square(128),
                painter: UMarkPainter(
                  color: AppColors.onBrand,
                  dotColor: AppColors.brandDot,
                  to: part(0, 0.5),
                  dotLift: (1 - drop) * 0.5,
                  dotScale: part(0.35, 0.45),
                ),
              ),
              const SizedBox(height: 24),
              Opacity(
                opacity: name,
                child: Transform.translate(
                  offset: Offset(0, 16 * (1 - name)),
                  child: Text(
                    'USync',
                    style: Theme.of(context)
                        .textTheme
                        .displaySmall
                        ?.copyWith(color: AppColors.onBrand),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
