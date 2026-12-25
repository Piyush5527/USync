import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_toast.dart';

/// On a top-level screen, the first back press only warns.
class DoubleBackToExit extends StatefulWidget {
  const DoubleBackToExit({super.key, required this.child});

  final Widget child;

  @override
  State<DoubleBackToExit> createState() => _DoubleBackToExitState();
}

class _DoubleBackToExitState extends State<DoubleBackToExit> {
  Timer? _window;

  @override
  void dispose() {
    _window?.cancel();
    super.dispose();
  }

  void _onBack() {
    if (_window?.isActive ?? false) {
      SystemNavigator.pop();
      return;
    }
    _window = Timer(const Duration(milliseconds: 2500), () {});
    AppToast.of(context).show('Press back again to exit');
  }

  @override
  Widget build(BuildContext context) {
    // Inner navigators report that there is nothing to go back to, and newer
    // Android would then close the app without asking Flutter.
    return NotificationListener<NavigationNotification>(
      onNotification: (notification) {
        if (notification.canHandlePop) return false;
        const NavigationNotification(canHandlePop: true).dispatch(this.context);
        return true;
      },
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _onBack();
        },
        child: widget.child,
      ),
    );
  }
}
