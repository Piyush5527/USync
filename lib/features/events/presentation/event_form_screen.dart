import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/failure.dart';
import '../../../core/time/calendar_date.dart';
import '../../../core/time/time_zone_service.dart';
import '../../../shared/widgets/widgets.dart';
import '../domain/event.dart';
import '../domain/event_validator.dart';
import 'event_labels.dart';
import 'zone_labels.dart';
import 'events_providers.dart';
import '../../reminders/presentation/reminder_permission_prompt.dart';

/// Opens the form in a dialog: a new item of [category], or edits [eventId].
Future<void> showEventFormDialog(
  BuildContext context, {
  String? eventId,
  EventCategory? category,
  CalendarDate? date,
}) =>
    showDialog<void>(
      context: context,
      // A stray tap outside must not discard what was typed.
      barrierDismissible: false,
      builder: (_) => Dialog(
        insetPadding: const EdgeInsets.all(AppSpacing.md),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 720),
          child: EventFormScreen(
            eventId: eventId,
            initialCategory: category,
            initialDate: date,
          ),
        ),
      ),
    );

/// Create (when [eventId] is null) or edit an event.
class EventFormScreen extends ConsumerWidget {
  const EventFormScreen({
    super.key,
    this.eventId,
    this.initialCategory,
    this.initialDate,
  });

  final String? eventId;
  final EventCategory? initialCategory;
  final CalendarDate? initialDate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = eventId;
    if (id == null) {
      return _EventForm(
        existing: null,
        initialCategory: initialCategory ?? EventCategory.event,
        initialDate: initialDate,
      );
    }
    return ref.watch(eventByIdProvider(id)).when(
          loading: () => const Scaffold(body: LoadingView()),
          error: (e, _) => Scaffold(
            appBar: AppBar(leading: const CloseButton()),
            body: ErrorState(
                error: e, onRetry: () => ref.invalidate(eventsProvider)),
          ),
          data: (event) => event == null
              ? Scaffold(
                  appBar: AppBar(leading: const CloseButton()),
                  body: const EmptyState(
                    icon: Icons.search_off,
                    title: 'Event not found',
                    message: 'It may have been deleted.',
                  ),
                )
              : _EventForm(existing: event, initialCategory: event.category),
        );
  }
}

class _EventForm extends ConsumerStatefulWidget {
  const _EventForm({
    required this.existing,
    required this.initialCategory,
    this.initialDate,
  });

  final Event? existing;
  final EventCategory initialCategory;
  final CalendarDate? initialDate;

  @override
  ConsumerState<_EventForm> createState() => _EventFormState();
}

class _EventFormState extends ConsumerState<_EventForm> {
  late final TextEditingController _title;
  late final TextEditingController _description;
  late EventCategory _category;
  late EventPriority _priority;
  late bool _allDay;
  late CalendarDate _date;
  late int _hour;
  late int _minute;
  late String _zone;
  Map<EventField, EventValidationError> _errors = const {};

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final zones = ref.read(timeZoneServiceProvider);
    final existing = widget.existing;
    _category = widget.initialCategory;
    _title = TextEditingController(text: existing?.title);
    _description = TextEditingController(text: existing?.description);
    _priority = existing?.priority ?? EventPriority.normal;
    _zone = zones.deviceZoneId;

    final now = zones.toWallTime(ref.read(clockProvider).now(), _zone);
    _allDay = _category == EventCategory.occasion;
    _date = widget.initialDate ?? now.date;
    _hour = (now.hour + 1) % 24;
    _minute = 0;
    if (_category == EventCategory.event && !now.date.isBefore(_date)) {
      // Late in the evening, the next full hour is tomorrow.
      _date = now.hour == 23
          ? CalendarDate.fromDateTime(
              DateTime.utc(now.date.year, now.date.month, now.date.day + 1))
          : now.date;
    }

    switch (existing?.when) {
      case AllDayWhen(:final date):
        _allDay = true;
        _date = date;
      case TimedWhen(:final startUtc, :final timeZone):
        _allDay = false;
        _zone = timeZone;
        final wall = zones.toWallTime(startUtc, timeZone);
        _date = wall.date;
        _hour = wall.hour;
        _minute = wall.minute;
      case null:
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  EventDraft _buildDraft() {
    final zones = ref.read(timeZoneServiceProvider);
    return EventDraft(
      title: _title.text,
      description: _description.text,
      category: _category,
      priority: _category == EventCategory.event ? _priority : null,
      when: _allDay
          ? AllDayWhen(_date)
          : TimedWhen(
              startUtc: zones.toUtc(WallTime(_date, _hour, _minute), _zone),
              timeZone: _zone,
            ),
    );
  }

  Future<void> _submit() async {
    final draft = _buildDraft();
    final errors = ref
        .read(eventValidatorProvider)
        .validate(draft, existing: widget.existing);
    setState(() => _errors = errors);
    if (errors.isNotEmpty) return;

    final saved = await ref
        .read(eventEditorProvider.notifier)
        .save(draft, existing: widget.existing);
    if (!saved || !mounted) return;
    await ensureReminderPermissions(context, ref, draft.priority);
    if (mounted) Navigator.of(context).pop();
  }

  CalendarDate get _today {
    final zones = ref.read(timeZoneServiceProvider);
    return zones
        .toWallTime(ref.read(clockProvider).now(), zones.deviceZoneId)
        .date;
  }

  Future<void> _pickDate() async {
    // Only occasions may be put in the past; an old event keeps its date.
    final earliest = _category == EventCategory.occasion
        ? const CalendarDate(1900, 1, 1)
        : (_date.isBefore(_today) ? _date : _today);
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(_date.year, _date.month, _date.day),
      firstDate: DateTime(earliest.year, earliest.month, earliest.day),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() => _date = CalendarDate.fromDateTime(picked));
    }
  }

  Future<void> _pickTime() async {
    final picked = await showWheelTimePicker(
      context,
      initialTime: TimeOfDay(hour: _hour, minute: _minute),
    );
    if (picked != null) {
      setState(() {
        _hour = picked.hour;
        _minute = picked.minute;
      });
    }
  }

  Future<void> _pickZone() async {
    final zones = ref.read(timeZoneServiceProvider);
    final at = ref.read(clockProvider).now();
    final picked = await showSearchPicker(
      context,
      title: 'Time zone',
      selected: _zone,
      options: [
        for (final id in {zones.deviceZoneId, ...zones.zoneIds})
          (id: id, label: zoneLabel(zones, id, at)),
      ],
    );
    if (picked != null) setState(() => _zone = picked);
  }

  /// What the chosen time reads on this phone, when the zones differ.
  String? _inYourZone(TimeZoneService zones) {
    final start = zones.toUtc(WallTime(_date, _hour, _minute), _zone);
    final here = zones.toWallTime(start, zones.deviceZoneId);
    if (here == WallTime(_date, _hour, _minute)) return null;
    return 'Your time: ${formatDate(context, here.date)}, '
        '${formatTime(context, here.hour, here.minute)}';
  }

  void _changeCategory(EventCategory category) {
    setState(() {
      if (category == EventCategory.event && _date.isBefore(_today)) {
        _date = _today;
      }
      _category = category;
      _allDay = category == EventCategory.occasion;
      _errors = const {};
    });
  }

  String? _error(EventField field) {
    final error = _errors[field];
    return error == null ? null : validationMessage(error);
  }

  Widget _section(String title, List<Widget> children) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(title),
            const SizedBox(height: AppSpacing.sm),
            ...children,
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final editor = ref.watch(eventEditorProvider);
    final isOccasion = _category == EventCategory.occasion;
    final theme = Theme.of(context);
    final noun = _category.label.toLowerCase();
    final zones = ref.watch(timeZoneServiceProvider);

    return Scaffold(
      appBar: AppBar(
        leading: const CloseButton(),
        titleTextStyle: theme.textTheme.titleLarge,
        title: Text(_isEdit ? 'Edit $noun' : 'Create $noun'),
      ),
      // Always reachable, however long the form is.
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: AppButton(
            label: _isEdit ? 'Save changes' : 'Create $noun',
            isLoading: editor.isLoading,
            onPressed: _submit,
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            if (!_isEdit) ...[
              SegmentedButton<EventCategory>(
                segments: [
                  for (final c in EventCategory.values)
                    ButtonSegment(
                      value: c,
                      label: Text(c == EventCategory.occasion
                          ? 'Occasion'
                          : 'Event or task'),
                      icon: Icon(c == EventCategory.occasion
                          ? Icons.cake_outlined
                          : Icons.event_outlined),
                    ),
                ],
                selected: {_category},
                onSelectionChanged: (s) => _changeCategory(s.first),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            _section('Details', [
              TextField(
                controller: _title,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: 'Title',
                  errorText: _error(EventField.title),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _description,
                textCapitalization: TextCapitalization.sentences,
                minLines: 2,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: 'Description (optional)',
                  errorText: _error(EventField.description),
                ),
              ),
            ]),
            _section('When', [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('All day'),
                value: _allDay,
                onChanged: (v) => setState(() => _allDay = v),
              ),
              PickerField(
                label: 'Date',
                value: formatDate(context, _date, full: true),
                icon: Icons.calendar_today_outlined,
                onTap: _pickDate,
                errorText: _allDay ? _error(EventField.when) : null,
              ),
              if (!_allDay) ...[
                const SizedBox(height: AppSpacing.md),
                PickerField(
                  label: 'Time',
                  value: formatTime(context, _hour, _minute),
                  icon: Icons.schedule,
                  onTap: _pickTime,
                  errorText: _error(EventField.when),
                ),
                const SizedBox(height: AppSpacing.sm),
                PickerField(
                  label: 'Time zone',
                  value: zoneLabel(zones, _zone, ref.read(clockProvider).now()),
                  icon: Icons.public,
                  onTap: _pickZone,
                ),
                if (_inYourZone(zones) case final here?) ...[
                  const SizedBox(height: AppSpacing.sm),
                  InfoBanner(icon: Icons.schedule, message: here),
                ],
              ],
              if (isOccasion) ...[
                const SizedBox(height: AppSpacing.sm),
                const InfoBanner(
                  icon: Icons.repeat,
                  message: 'Occasions repeat every year.',
                ),
              ],
            ]),
            if (!isOccasion) ...[
              const SectionHeader('Priority'),
              const SizedBox(height: AppSpacing.sm),
              PriorityPicker<EventPriority>(
                options: [
                  for (final p in EventPriority.values)
                    (value: p, level: p.index + 1, label: p.label),
                ],
                value: _priority,
                onChanged: (p) => setState(() => _priority = p),
              ),
              const SizedBox(height: AppSpacing.sm),
              InfoBanner(message: _priority.behavior),
            ],
            if (editor.hasError) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                failureMessage(editor.error!),
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
