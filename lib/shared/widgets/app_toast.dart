import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme/app_spacing.dart';

/// Short message floating above everything. Get it before any `await` or
/// navigation; it stays usable after the screen is gone.
class AppToast {
  AppToast.of(BuildContext context)
      : _overlay = Overlay.of(context, rootOverlay: true);

  final OverlayState _overlay;

  static OverlayEntry? _current;

  void show(String message) {
    if (!_overlay.mounted) return;
    _remove(_current);
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _Toast(message: message, onDone: () => _remove(entry)),
    );
    _current = entry;
    _overlay.insert(entry);
  }

  static void _remove(OverlayEntry? entry) {
    if (entry == null || entry != _current) return;
    _current = null;
    if (entry.mounted) entry.remove();
  }
}

class _Toast extends StatefulWidget {
  const _Toast({required this.message, required this.onDone});

  final String message;
  final VoidCallback onDone;

  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> {
  late final Timer _timer =
      Timer(const Duration(milliseconds: 2500), widget.onDone);

  @override
  void initState() {
    super.initState();
    _timer; // Starts the countdown.
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Positioned(
      left: AppSpacing.lg,
      right: AppSpacing.lg,
      bottom: MediaQuery.viewInsetsOf(context).bottom +
          MediaQuery.paddingOf(context).bottom +
          96,
      child: IgnorePointer(
        child: Center(
          child: Semantics(
            liveRegion: true,
            child: Material(
              color: scheme.inverseSurface,
              borderRadius: BorderRadius.circular(24),
              elevation: 3,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md, vertical: AppSpacing.sm + 2),
                child: Text(
                  widget.message,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: scheme.onInverseSurface),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
