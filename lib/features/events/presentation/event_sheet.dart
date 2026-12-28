import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/failure.dart';
import '../../../core/time/calendar_date.dart';
import '../../../shared/widgets/widgets.dart';
import '../../reminders/presentation/reminder_permission_prompt.dart';
import '../domain/event.dart';
import '../domain/event_validator.dart';
import 'event_labels.dart';
import 'events_providers.dart';
import 'reminder_draft.dart';
import 'schedule_sheet.dart';

/// Adds a new item, or edits [existing]. Returns what was saved.
///
/// A [date] or the occasion [category] starts with "Notify me" filled in;
/// otherwise the new item is a plain to-do until it is turned on.
Future<Event?> showEventSheet(
  BuildContext context, {
  Event? existing,
  EventCategory? category,
  CalendarDate? date,
}) =>
    showModalBottomSheet<Event>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      // A stray tap outside must not discard what was typed.
      isDismissible: false,
      enableDrag: false,
      builder: (_) =>
          _EventSheet(existing: existing, category: category, date: date),
    );

class _EventSheet extends ConsumerStatefulWidget {
  const _EventSheet({this.existing, this.category, this.date});

  final Event? existing;
  final EventCategory? category;
  final CalendarDate? date;

  @override
  ConsumerState<_EventSheet> createState() => _EventSheetState();
}

class _EventSheetState extends ConsumerState<_EventSheet> {
  late final _title = TextEditingController(text: widget.existing?.title);
  late final _description =
      TextEditingController(text: widget.existing?.description);
  late bool _showDescription = _description.text.isNotEmpty;
  ReminderDraft? _reminder;
  Map<EventField, EventValidationError> _errors = const {};

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    if (existing != null) {
      _reminder = ReminderDraft.of(existing, ref.read(timeZoneServiceProvider));
    } else if (widget.date != null ||
        widget.category == EventCategory.occasion) {
      _reminder = _startingReminder();
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  ReminderDraft _startingReminder() => ReminderDraft.startingAt(
        ref.read(clockProvider).now(),
        ref.read(timeZoneServiceProvider),
        date: widget.date,
        occasion: widget.category == EventCategory.occasion,
      );

  /// An item imported from Google keeps its date.
  bool get _canRemoveReminder => !(widget.existing?.isFromGoogle ?? false);

  Future<void> _editReminder() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final picked = await showScheduleSheet(
      context,
      initial: _reminder ?? _startingReminder(),
      existing: widget.existing,
    );
    if (picked != null && mounted) {
      setState(() {
        _reminder = picked;
        _errors = const {};
      });
    }
  }

  Future<void> _save() async {
    final draft = draftFrom(
      title: _title.text,
      description: _description.text,
      reminder: _reminder,
      zones: ref.read(timeZoneServiceProvider),
    );
    final errors = ref
        .read(eventValidatorProvider)
        .validate(draft, existing: widget.existing);
    setState(() => _errors = errors);
    if (errors.isNotEmpty) return;

    final toast = AppToast.of(context);
    final saved = await ref
        .read(eventEditorProvider.notifier)
        .save(draft, existing: widget.existing);
    if (saved == null || !mounted) return;
    if (saved.isUndated) {
      if (widget.existing == null) toast.show('Added to your to-dos');
    } else {
      await ensureReminderPermissions(context, ref, saved.priority);
    }
    if (mounted) Navigator.of(context).pop(saved);
  }

  String _summary(ReminderDraft reminder) => [
        formatDate(context, reminder.date),
        reminder.allDay
            ? 'All day'
            : formatTime(context, reminder.hour, reminder.minute),
        if (reminder.repeat != null) reminder.repeat.label,
        if (reminder.priority != EventPriority.normal) reminder.priority.label,
      ].join(' · ');

  String? _error(EventField field) {
    final error = _errors[field];
    return error == null ? null : validationMessage(error);
  }

  @override
  Widget build(BuildContext context) {
    final editor = ref.watch(eventEditorProvider);
    final theme = Theme.of(context);
    final reminder = _reminder;
    final noun = (reminder?.isOccasion ?? false) ? 'occasion' : 'to-do';

    return Padding(
      // Stays above the keyboard.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ValueListenableBuilder(
              valueListenable: _title,
              builder: (_, value, __) => SheetHeader(
                title: widget.existing == null ? 'New $noun' : 'Edit $noun',
                isLoading: editor.isLoading,
                onSave: value.text.trim().isEmpty ? null : _save,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md, 0, AppSpacing.md, AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    key: const Key('item-title'),
                    controller: _title,
                    autofocus: widget.existing == null,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      hintText: 'New $noun',
                      errorText: _error(EventField.title),
                    ),
                  ),
                  if (_showDescription) ...[
                    const SizedBox(height: AppSpacing.sm),
                    TextField(
                      controller: _description,
                      textCapitalization: TextCapitalization.sentences,
                      minLines: 2,
                      maxLines: 4,
                      decoration: InputDecoration(
                        labelText: 'Description',
                        errorText: _error(EventField.description),
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.sm),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      reminder == null
                          ? Icons.notifications_none
                          : Icons.notifications_active,
                      color:
                          reminder == null ? null : theme.colorScheme.primary,
                    ),
                    title: const Text('Notify me'),
                    subtitle:
                        reminder == null ? null : Text(_summary(reminder)),
                    trailing: reminder == null || !_canRemoveReminder
                        ? null
                        : IconButton(
                            tooltip: 'Remove reminder',
                            icon: const Icon(Icons.close),
                            onPressed: () => setState(() => _reminder = null),
                          ),
                    onTap: _editReminder,
                  ),
                  if (_error(EventField.when) case final message?)
                    Text(message,
                        style: TextStyle(color: theme.colorScheme.error)),
                  if (!_showDescription)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        onPressed: () =>
                            setState(() => _showDescription = true),
                        icon: const Icon(Icons.notes),
                        label: const Text('Add description'),
                      ),
                    ),
                  if (editor.hasError)
                    Text(
                      failureMessage(editor.error!),
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
