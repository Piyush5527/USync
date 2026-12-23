import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
    _push.openRoomId = widget.roomId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ensureReminderPermissions(context, ref, EventPriority.high);
      }
    });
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
    _push.openRoomId = visible ? widget.roomId : null;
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

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(currentUserProvider)?.uid;
    final room = ref.watch(roomProvider(widget.roomId)).valueOrNull;
    final messages = ref.watch(messagesProvider(widget.roomId));
    // Kept loaded for the names in read receipts.
    ref.watch(roomMembersProvider(widget.roomId));

    return Scaffold(
      appBar: AppBar(title: Text(room?.name ?? 'Messages')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: AsyncValueView<List<RoomMessage>>(
                value: messages,
                onRetry: () => ref.invalidate(messagesProvider(widget.roomId)),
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
                    padding: const EdgeInsets.all(AppSpacing.md),
                    itemCount: items.length,
                    itemBuilder: (context, i) {
                      final message = items[i];
                      final mine = message.senderUid == uid;
                      return MessageBubble(
                        message: message,
                        mine: mine,
                        // The list is reversed: i + 1 is the one before.
                        showSender: i + 1 == items.length ||
                            items[i + 1].senderUid != message.senderUid,
                        time: _time(message.sentAt),
                        onTap: mine ? () => _showReceipts(message) : null,
                      );
                    },
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.sm, AppSpacing.sm, AppSpacing.sm, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: PriorityPicker<bool>(
                  options: const [
                    (value: false, level: 1, label: 'Normal'),
                    (value: true, level: 2, label: 'High'),
                  ],
                  value: _high,
                  onChanged: (high) => setState(() => _high = high),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _text,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: maxMessageLength,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        hintText: 'Message',
                        counterText: '',
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  IconButton.filled(
                    tooltip: 'Send',
                    icon: const Icon(Icons.send),
                    onPressed: _sending ? null : _send,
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
