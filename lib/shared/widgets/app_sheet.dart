import 'package:flutter/material.dart';

/// Every bottom sheet goes through here, so that its content stays above both
/// the keyboard and the phone's navigation bar.
Future<T?> showAppSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool isDismissible = true,
  bool enableDrag = true,
  bool useRootNavigator = true,
  double? heightFactor,
}) =>
    showModalBottomSheet<T>(
      context: context,
      useRootNavigator: useRootNavigator,
      isScrollControlled: true,
      // Covers the top and sides only; [SheetBody] handles the bottom.
      useSafeArea: true,
      isDismissible: isDismissible,
      enableDrag: enableDrag,
      builder: (context) {
        final body = SheetBody(child: builder(context));
        return heightFactor == null
            ? body
            : FractionallySizedBox(heightFactor: heightFactor, child: body);
      },
    );

class SheetBody extends StatelessWidget {
  const SheetBody({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(top: false, child: child),
      );
}
