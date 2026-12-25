import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/failure.dart';
import '../../../shared/widgets/widgets.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../events/domain/event.dart';
import '../../reminders/presentation/reminder_permission_prompt.dart';
import '../../rooms/presentation/rooms_providers.dart';
import '../domain/message.dart';
import '../domain/message_repository.dart';
import 'message_bubble.dart';
import 'message_composer.dart';
import 'messages_providers.dart';

class RoomChatScreen extends ConsumerStatefulWidget {
  const RoomChatScreen({super.key, required this.roomId});

  final String roomId;

  @override
  ConsumerState<RoomChatScreen> createState() => _RoomChatScreenState();
}

class _RoomChatScreenState extends ConsumerState<RoomChatScreen>
    with WidgetsBindingObserver {
  final _text = TextEditingController();
  late final PushService _push = ref.read(pushServiceProvider);
  final _marking = <String>{};
  bool _high = false;
  bool _sending = false;

  /// Kept until the send succeeds, so a retry cannot post twice.
  String? _pendingId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || ref.read(askedMessagePermissionProvider)) return;
      ref.read(askedMessagePermissionProvider.notifier).state = true;
      ensureReminderPermissions(context, ref, EventPriority.high);
    });
  }

  /// Notifications are held back only while this chat is what you see.
  /// Also runs when a screen on top of it opens or closes.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final current = ModalRoute.of(context)?.isCurrent ?? true;
    _push.openRoomId = current ? widget.roomId : null;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _push.openRoomId = null;
    _text.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final visible = state == AppLifecycleState.resumed;
    final current = ModalRoute.of(context)?.isCurrent ?? true;
    _push.openRoomId = visible && current ? widget.roomId : null;
    if (visible) setState(() {});
  }

  /// A message counts as read only when it is on screen in the open app.
  Future<void> _markRead(List<RoomMessage> messages, String uid) async {
    final state = WidgetsBinding.instance.lifecycleState;
    if (state != null && state != AppLifecycleState.resumed) return;
    final unread = [
      for (final m in messages)
        if (m.isUnreadBy(uid) && !_marking.contains(m.id)) m.id,
    ];
    if (unread.isEmpty) return;
    _marking.addAll(unread);
    final reminders = ref.read(reminderSchedulerProvider);
    final repository = ref.read(messageRepositoryProvider);
    try {
      for (final id in unread) {
        await reminders.cancel(messageKey(widget.roomId, id));
      }
      await repository.markRead(widget.roomId, unread);
    } on Object catch (e) {
      // Tried again the next time the list changes.
      _marking.removeAll(unread);
      if (mounted) ref.read(loggerProvider).error('messages.read_failed', e);
    }
  }

  Future<void> _send() async {
    final text = _text.text.trim();
    if (text.isEmpty || _sending) return;
    final toast = AppToast.of(context);
    final repository = ref.read(messageRepositoryProvider);
    final id = _pendingId ??= repository.newId();
    setState(() => _sending = true);
    try {
      await repository.send(
        widget.roomId,
        id: id,
        text: text,
        priority: _high ? MessagePriority.high : MessagePriority.normal,
      );
      _pendingId = null;
      _text.clear();
      if (mounted) setState(() => _high = false);
    } on Object catch (e) {
      toast.show(failureMessage(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  String _time(DateTime? at) {
    if (at == null) return 'Sending…';
    final local = at.toLocal();
    final l10n = MaterialLocalizations.of(context);
    final time = l10n.formatTimeOfDay(TimeOfDay.fromDateTime(local));
    final now = ref.read(clockProvider).now().toLocal();
    return DateUtils.isSameDay(local, now)
        ? time
        : '${l10n.formatShortMonthDay(local)}, $time';
  }

  void _showReceipts(RoomMessage message) {
    final members =
        ref.read(roomMembersProvider(widget.roomId)).valueOrNull ?? const [];
    final names = {for (final m in members) m.uid: m.displayName};
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            const SectionHeader('Read receipts'),
            for (final uid in message.recipientUids)
              ListTile(
                leading: Icon(message.readBy.containsKey(uid)
                    ? Icons.done_all
                    : Icons.schedule),
                title: Text(names[uid] ?? 'Former member'),
                subtitle: Text(message.readBy.containsKey(uid)
                    ? 'Read ${_time(message.readBy[uid])}'
                    : 'Not read yet'),
              ),
          ],
        ),
      ),
    );
  }

  /// "Today", "Yesterday" or the date, shown between days.
  String _day(DateTime date) {
    final today = DateUtils.dateOnly(ref.read(clockProvider).now().toLocal());
    final day = DateUtils.dateOnly(date);
    if (day == today) return 'Today';
    if (day == DateUtils.addDaysToDate(today, -1)) return 'Yesterday';
    final l10n = MaterialLocalizations.of(context);
    return day.year == today.year
        ? l10n.formatMediumDate(day)
        : l10n.formatShortDate(day);
  }

  DateTime _sentAt(RoomMessage message) =>
      (message.sentAt ?? ref.read(clockProvider).now()).toLocal();

  Widget _item(List<RoomMessage> items, int i, String? uid) {
    final message = items[i];
    final mine = message.senderUid == uid;
    final sentAt = _sentAt(message);
    // The list is reversed: i + 1 is the one before.
    final before = i + 1 < items.length ? items[i + 1] : null;
    final newDay =
        before == null || !DateUtils.isSameDay(_sentAt(before), sentAt);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (newDay) _DayChip(_day(sentAt)),
        MessageBubble(
          message: message,
          mine: mine,
          firstOfRun: newDay || before.senderUid != message.senderUid,
          time: message.sentAt == null
              ? ''
              : MaterialLocalizations.of(context)
                  .formatTimeOfDay(TimeOfDay.fromDateTime(sentAt)),
          onTap: mine ? () => _showReceipts(message) : null,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(currentUserProvider)?.uid;
    final roomValue = ref.watch(roomProvider(widget.roomId));
    final room = roomValue.valueOrNull;
    final messages = ref.watch(messagesProvider(widget.roomId));
    final members =
        ref.watch(roomMembersProvider(widget.roomId)).valueOrNull ?? const [];
    final theme = Theme.of(context);

    // Closed, left or removed.
    if (roomValue.hasValue && room == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Room')),
        body: const EmptyState(
          icon: Icons.search_off,
          title: 'Room not available',
          message: 'It may have been closed, or you are no longer a member.',
        ),
      );
    }

    final names = [
      for (final m in members) m.uid == uid ? 'You' : m.displayName,
    ].join(', ');

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        backgroundColor: theme.colorScheme.surface,
        title: Tooltip(
          message: 'Room info',
          child: InkWell(
            onTap: () => context.push('/rooms/${widget.roomId}/info'),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: theme.colorScheme.primaryContainer,
                  foregroundColor: theme.colorScheme.onPrimaryContainer,
                  child: const Icon(Icons.groups),
                ),
                const SizedBox(width: AppSpacing.sm + 4),
                Expanded(
                  child: ConstrainedBox(
                    constraints:
                        const BoxConstraints(minHeight: AppSpacing.touch),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(room?.name ?? 'Room',
                            style: theme.textTheme.titleLarge,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                        Text(names.isEmpty ? 'Tap for room info' : names,
                            style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: DoodleBackground(
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: AsyncValueView<List<RoomMessage>>(
                  value: messages,
                  onRetry: () =>
                      ref.invalidate(messagesProvider(widget.roomId)),
                  data: (items) {
                    if (items.isEmpty) {
                      return const EmptyState(
                        icon: Icons.chat_bubble_outline,
                        title: 'No messages yet',
                        message: 'Say hello. Only messages sent after you '
                            'joined are shown here.',
                      );
                    }
                    if (uid != null &&
                        (ModalRoute.of(context)?.isCurrent ?? true)) {
                      WidgetsBinding.instance
                          .addPostFrameCallback((_) => _markRead(items, uid));
                    }
                    return ListView.builder(
                      reverse: true,
                      padding:
                          const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                      itemCount: items.length,
                      itemBuilder: (context, i) => _item(items, i, uid),
                    );
                  },
                ),
              ),
              MessageComposer(
                controller: _text,
                high: _high,
                onHighChanged: (high) => setState(() => _high = high),
                onSend: _sending ? null : _send,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Container(
        margin: const EdgeInsets.only(top: AppSpacing.sm),
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm + 4, vertical: AppSpacing.xs),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        ),
        child: Text(label, style: theme.textTheme.labelSmall),
      ),
    );
  }
}
