import 'package:flutter/material.dart';

import '../../app/theme/app_spacing.dart';

/// A dialog to pick one of many labels by typing part of it.
Future<String?> showSearchPicker(
  BuildContext context, {
  required String title,
  required List<({String id, String label})> options,
  String? selected,
}) =>
    showDialog<String>(
      context: context,
      builder: (_) => _SearchPicker(title, options, selected),
    );

class _SearchPicker extends StatefulWidget {
  const _SearchPicker(this.title, this.options, this.selected);

  final String title;
  final List<({String id, String label})> options;
  final String? selected;

  @override
  State<_SearchPicker> createState() => _SearchPickerState();
}

class _SearchPickerState extends State<_SearchPicker> {
  var _query = '';

  /// Spaces match the underscores in names such as New_York.
  static String _plain(String text) => text.toLowerCase().replaceAll('_', ' ');

  @override
  Widget build(BuildContext context) {
    final wanted = _plain(_query.trim());
    final found = [
      for (final option in widget.options)
        if (_plain(option.label).contains(wanted)) option,
    ];
    return AlertDialog(
      title: Text(widget.title),
      contentPadding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      content: SizedBox(
        width: double.maxFinite,
        height: 420,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: TextField(
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Search',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Expanded(
              child: found.isEmpty
                  ? const Center(child: Text('Nothing found'))
                  : ListView.builder(
                      itemCount: found.length,
                      itemBuilder: (context, i) => ListTile(
                        title: Text(found[i].label),
                        selected: found[i].id == widget.selected,
                        onTap: () => Navigator.of(context).pop(found[i].id),
                      ),
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}
