import 'package:flutter/material.dart';

import '../../app/theme/app_spacing.dart';

/// Rows sharing one surface, separated by hairlines.
class ListGroup extends StatelessWidget {
  const ListGroup({super.key, required this.children, this.indent = 16});

  final List<Widget> children;

  /// Where the dividers start, to line them up with the row text.
  final double indent;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(indent: indent, endIndent: AppSpacing.md),
            children[i],
          ],
        ],
      ),
    );
  }
}
