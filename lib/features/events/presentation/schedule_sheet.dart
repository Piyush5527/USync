import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/time/calendar_date.dart';
import '../../../core/time/time_zone_service.dart';
import '../../../shared/widgets/widgets.dart';
import '../domain/event.dart';
import '../domain/event_validator.dart';
import 'event_labels.dart';
import 'reminder_draft.dart';
import 'zone_labels.dart';

/// Date, time, repeat and priority. Null if closed without saving.
Future<ReminderDraft?> showScheduleSheet(
  BuildContext context, {
  required ReminderDraft initial,
  Event? existing,
}) =>
    showModalBottomSheet<ReminderDraft>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      // Dragging would fight with the wheels.
      enableDrag: false,
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.95,
        child: _ScheduleSheet(initial: initial, existing: existing),
      ),
    );

enum _Picker { calendar, dateWheel, timeWheel }

class _ScheduleSheet extends ConsumerStatefulWidget {
  const _ScheduleSheet({required this.initial, this.existing});

  final ReminderDraft initial;
  final Event? existing;

  @override
  ConsumerState<_ScheduleSheet> createState() => _ScheduleSheetState();
}

class _ScheduleSheetState extends ConsumerState<_ScheduleSheet> {
  late var _draft = widget.initial;
  var _picker = _Picker.calendar;
  String? _error;

  CalendarDate get _today {
    final zones = ref.read(timeZoneServiceProvider);
    return zones
        .toWallTime(ref.read(clockProvider).now(), zones.deviceZoneId)
        .date;
  }

  /// Only occasions may be put in the past; an old item keeps its date.
  CalendarDate get _earliest {
    if (_draft.isOccasion) return const CalendarDate(1900, 1, 1);
    final started = widget.initial.date;
    return widget.existing != null && started.isBefore(_today)
        ? started
        : _today;
  }

  void _change(ReminderDraft draft) => setState(() {
        _draft = draft;
        _error = null;
      });

  void _setRepeat(RecurrenceFrequency? repeat) {
    var next = _draft.copyWith(repeat: () => repeat);
    // Birthdays and the like are usually for the whole day.
    if (next.isOccasion && !_draft.isOccasion) {
      next = next.copyWith(allDay: true);
    } else if (!next.isOccasion && _draft.isOccasion) {
      next = next.copyWith(allDay: false);
    }
    _change(next);
    if (_draft.date.isBefore(_earliest)) {
      _change(_draft.copyWith(date: _earliest));
    }
  }

  void _openTime() => setState(() {
        _draft = _draft.copyWith(allDay: false);
        _picker = _Picker.timeWheel;
      });

  void _save() {
    final errors = ref.read(eventValidatorProvider).validate(
          draftFrom(
            // Only the time is being checked here.
            title: '-',
            description: '',
            reminder: _draft,
            zones: ref.read(timeZoneServiceProvider),
          ),
          existing: widget.existing,
        );
    final error = errors[EventField.when];
    if (error != null) {
      setState(() => _error = validationMessage(error));
      return;
    }
    Navigator.of(context).pop(_draft);
  }

  Future<void> _pickZone() async {
    final zones = ref.read(timeZoneServiceProvider);
    final at = ref.read(clockProvider).now();
    final picked = await showSearchPicker(
      context,
      title: 'Time zone',
      selected: _draft.zone,
      options: [
        for (final id in {zones.deviceZoneId, ...zones.zoneIds})
          (id: id, label: zoneLabel(zones, id, at)),
      ],
    );
    if (picked != null) _change(_draft.copyWith(zone: picked));
  }

  /// What the chosen time reads on this phone, when the zones differ.
  String? _inYourZone(TimeZoneService zones) {
    final chosen = WallTime(_draft.date, _draft.hour, _draft.minute);
    final here =
        zones.toWallTime(zones.toUtc(chosen, _draft.zone), zones.deviceZoneId);
    if (here == chosen) return null;
    return 'Your time: ${formatDate(context, here.date)}, '
        '${formatTime(context, here.hour, here.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        SheetHeader(title: 'Schedule reminder', onSave: _save),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.md, 0, AppSpacing.md, AppSpacing.lg),
            children: [
              if (_error case final error?) ...[
                Text(error, style: TextStyle(color: theme.colorScheme.error)),
                const SizedBox(height: AppSpacing.sm),
              ],
              _whenCard(context),
              const SizedBox(height: AppSpacing.lg),
              const SectionHeader('Priority'),
              const SizedBox(height: AppSpacing.sm),
              PriorityPicker<EventPriority>(
                options: [
                  for (final p in EventPriority.values)
                    (value: p, level: p.index + 1, label: p.label),
                ],
                value: _draft.priority,
                onChanged: (p) => _change(_draft.copyWith(priority: p)),
              ),
              const SizedBox(height: AppSpacing.sm),
              InfoBanner(message: _draft.priority.behavior),
              const SizedBox(height: AppSpacing.sm),
              _moreOptions(context),
            ],
          ),
        ),
      ],
    );
  }

  Widget _whenCard(BuildContext context) {
    final date = _draft.date;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.sm,
            children: [
              const Text('Remind me on'),
              ChoiceChip(
                label: Text(formatDate(context, date)),
                showCheckmark: false,
                selected: _picker != _Picker.timeWheel,
                onSelected: (_) => setState(() => _picker = _Picker.calendar),
              ),
              ChoiceChip(
                label: Text(_draft.allDay
                    ? 'All day'
                    : formatTime(context, _draft.hour, _draft.minute)),
                showCheckmark: false,
                selected: _picker == _Picker.timeWheel,
                onSelected: (_) => _openTime(),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          _pickerArea(context),
          const Divider(),
          PopupMenuButton<int>(
            tooltip: 'Repeat',
            onSelected: (i) =>
                _setRepeat(i == 0 ? null : RecurrenceFrequency.values[i - 1]),
            itemBuilder: (_) => [
              for (var i = 0; i <= RecurrenceFrequency.values.length; i++)
                PopupMenuItem(
                  value: i,
                  child: Text(
                      (i == 0 ? null : RecurrenceFrequency.values[i - 1])
                          .label),
                ),
            ],
            child: ListTile(
              title: const Text('Repeat'),
              subtitle:
                  _draft.isOccasion ? const Text('Saved as an occasion') : null,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_draft.repeat.label),
                  const Icon(Icons.unfold_more),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pickerArea(BuildContext context) {
    final date = _draft.date;
    switch (_picker) {
      case _Picker.calendar:
        return MonthCalendar(
          selected: date,
          today: _today,
          markers: const {},
          firstDate: _earliest,
          onTitleTap: () => setState(() => _picker = _Picker.dateWheel),
          onSelected: (day) => _change(_draft.copyWith(date: day)),
        );
      case _Picker.dateWheel:
        final first = _earliest;
        return Column(
          children: [
            TextButton.icon(
              onPressed: () => setState(() => _picker = _Picker.calendar),
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.arrow_drop_up),
              label: Text(MaterialLocalizations.of(context)
                  .formatMonthYear(DateTime(date.year, date.month))),
            ),
            SizedBox(
              height: 200,
              child: CupertinoDatePicker(
                key: ValueKey(first),
                mode: CupertinoDatePickerMode.date,
                dateOrder: DatePickerDateOrder.dmy,
                initialDateTime: DateTime(date.year, date.month, date.day),
                minimumDate: DateTime(first.year, first.month, first.day),
                maximumDate: DateTime(MonthCalendar.lastYear, 12, 31),
                onDateTimeChanged: (value) => _change(
                    _draft.copyWith(date: CalendarDate.fromDateTime(value))),
              ),
            ),
          ],
        );
      case _Picker.timeWheel:
        return SizedBox(
          height: 200,
          child: CupertinoDatePicker(
            mode: CupertinoDatePickerMode.time,
            use24hFormat: MediaQuery.alwaysUse24HourFormatOf(context),
            initialDateTime: DateTime(2000, 1, 1, _draft.hour, _draft.minute),
            onDateTimeChanged: (value) => _change(
                _draft.copyWith(hour: value.hour, minute: value.minute)),
          ),
        );
    }
  }

  Widget _moreOptions(BuildContext context) {
    final zones = ref.watch(timeZoneServiceProvider);
    return ExpansionTile(
      title: const Text('More options'),
      shape: const Border(),
      collapsedShape: const Border(),
      tilePadding: EdgeInsets.zero,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('All day'),
          subtitle: const Text('Reminds at 9:00 in the morning'),
          value: _draft.allDay,
          onChanged: (v) => setState(() {
            _draft = _draft.copyWith(allDay: v);
            _picker = _Picker.calendar;
            _error = null;
          }),
        ),
        if (!_draft.allDay) ...[
          PickerField(
            label: 'Time zone',
            value: zoneLabel(zones, _draft.zone, ref.read(clockProvider).now()),
            icon: Icons.public,
            onTap: _pickZone,
          ),
          if (_inYourZone(zones) case final here?) ...[
            const SizedBox(height: AppSpacing.sm),
            InfoBanner(icon: Icons.schedule, message: here),
          ],
        ],
      ],
    );
  }
}
