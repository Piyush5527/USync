import 'package:flutter/material.dart';

import '../../app/theme/app_spacing.dart';
import '../../core/time/calendar_date.dart';

/// One month with coloured dots under the days that have something.
class MonthCalendar extends StatelessWidget {
  const MonthCalendar({
    super.key,
    required this.selected,
    required this.today,
    required this.markers,
    required this.onSelected,
    this.firstDate,
    this.onTitleTap,
  });

  /// The month shown is the month of this day.
  final CalendarDate selected;
  final CalendarDate today;

  /// Dot colours per day, most important first.
  final Map<CalendarDate, List<Color>> markers;
  final ValueChanged<CalendarDate> onSelected;

  /// Earlier days cannot be chosen.
  final CalendarDate? firstDate;

  /// When set, the month and year are one button instead of two lists.
  final VoidCallback? onTitleTap;

  bool _tooEarly(CalendarDate date) =>
      firstDate != null && date.isBefore(firstDate!);

  static const firstYear = 1900;
  static const lastYear = 2100;
  static const _months = [
    'January', 'February', 'March', 'April', 'May', 'June', //
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  /// Shows a month, selecting today when it is in it and else its first day.
  void _show(int year, int month) {
    final target = DateTime(year, month);
    if (target.year < firstYear || target.year > lastYear) return;
    final isThisMonth =
        target.year == today.year && target.month == today.month;
    var date = isThisMonth ? today : CalendarDate(target.year, target.month, 1);
    if (_tooEarly(date)) {
      final first = firstDate!;
      // Nothing to show in a month that is wholly over.
      if (target.year != first.year || target.month != first.month) return;
      date = first;
    }
    onSelected(date);
  }

  void _move(int months) => _show(selected.year, selected.month + months);

  Widget _dropdown(
    BuildContext context, {
    required String label,
    required int value,
    required Map<int, String> options,
    required ValueChanged<int> onChanged,
  }) =>
      Semantics(
        label: label,
        child: DropdownButton<int>(
          key: ValueKey(label),
          value: value,
          isDense: true,
          underline: const SizedBox.shrink(),
          menuMaxHeight: 320,
          style: Theme.of(context).textTheme.titleMedium,
          items: [
            for (final option in options.entries)
              DropdownMenuItem(value: option.key, child: Text(option.value)),
          ],
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
      );

  Widget _title(BuildContext context) => TextButton.icon(
        onPressed: onTitleTap,
        iconAlignment: IconAlignment.end,
        icon: const Icon(Icons.arrow_drop_down),
        label: Text(
          MaterialLocalizations.of(context)
              .formatMonthYear(DateTime(selected.year, selected.month)),
          style: Theme.of(context).textTheme.titleMedium,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = MaterialLocalizations.of(context);
    final first = l10n.firstDayOfWeekIndex; // 0 is Sunday.
    final firstDay = DateTime(selected.year, selected.month);
    final leading = (firstDay.weekday % 7 - first + 7) % 7;
    final length = CalendarDate.daysInMonth(selected.year, selected.month);

    return GestureDetector(
      onHorizontalDragEnd: (details) {
        final speed = details.primaryVelocity ?? 0;
        if (speed != 0) _move(speed < 0 ? 1 : -1);
      },
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Previous month',
                icon: const Icon(Icons.chevron_left),
                onPressed: () => _move(-1),
              ),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: onTitleTap != null
                      ? _title(context)
                      : Row(
                          children: [
                            _dropdown(
                              context,
                              label: 'Month',
                              value: selected.month,
                              options: {
                                for (var m = 1; m <= 12; m++) m: _months[m - 1]
                              },
                              onChanged: (m) => _show(selected.year, m),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            _dropdown(
                              context,
                              label: 'Year',
                              value: selected.year,
                              options: {
                                for (var y = firstYear; y <= lastYear; y++)
                                  y: '$y'
                              },
                              onChanged: (y) => _show(y, selected.month),
                            ),
                          ],
                        ),
                ),
              ),
              IconButton(
                tooltip: 'Next month',
                icon: const Icon(Icons.chevron_right),
                onPressed: () => _move(1),
              ),
            ],
          ),
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: ExcludeSemantics(
                    child: Text(
                      l10n.narrowWeekdays[(first + i) % 7],
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelSmall
                          ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ),
                ),
            ],
          ),
          for (var week = 0; week * 7 < leading + length; week++)
            Row(
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: _cell(context, week * 7 + i - leading + 1, length),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _cell(BuildContext context, int day, int length) {
    if (day < 1 || day > length) return const SizedBox.shrink();
    final date = CalendarDate(selected.year, selected.month, day);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dots = markers[date] ?? const <Color>[];
    final isSelected = date == selected;
    final isToday = date == today;
    final onTap = _tooEarly(date) ? null : () => onSelected(date);
    final full = MaterialLocalizations.of(context)
        .formatFullDate(DateTime(date.year, date.month, date.day));

    return Semantics(
      button: true,
      selected: isSelected,
      label: dots.isEmpty ? full : '$full, ${dots.length} items',
      enabled: onTap != null,
      excludeSemantics: true,
      onTap: onTap,
      child: InkResponse(
        onTap: onTap,
        child: SizedBox(
          height: AppSpacing.touch,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isSelected
                      ? scheme.primary
                      : isToday
                          ? scheme.primaryContainer
                          : null,
                ),
                child: Text(
                  '$day',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: onTap == null
                        ? scheme.outline
                        : isSelected
                            ? scheme.onPrimary
                            : isToday
                                ? scheme.onPrimaryContainer
                                : null,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              SizedBox(
                height: 6,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final color in dots.take(3))
                      Container(
                        width: 6,
                        height: 6,
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        decoration:
                            BoxDecoration(color: color, shape: BoxShape.circle),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
