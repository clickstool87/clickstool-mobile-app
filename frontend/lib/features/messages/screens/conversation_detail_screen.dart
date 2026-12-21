import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../data/messages_repository.dart';
import '../data/typing_status.dart';
import '../models/conversation.dart';
import '../widgets/messages_header.dart';
import '../../../shared/widgets/app_alert.dart';
import '../../../shared/widgets/loading_dots.dart';
import '../../../shared/widgets/keyboard.dart';
import '../../../shared/widgets/press_feedback.dart';
import '../../../shared/widgets/motion.dart';

/// One message as the chat shows it.
class ChatMessage {
  const ChatMessage({
    required this.text,
    required this.time,
    required this.mine,
    this.label,
  });

  final String text;
  final String time;
  final bool mine;

  /// Sender name shown above the bubble, e.g. "Clicksone Assistant".
  final String? label;
}

/// Sample thread shown until the conversation comes from the backend.
const demoChatMessages = [
  ChatMessage(
    text: 'Hi! Welcome to Clicksone. How can we help you today?',
    time: '10:30 AM',
    mine: false,
  ),
  ChatMessage(
    text: 'Hi! I need a new logo for my clothing brand.',
    time: '10:32 AM',
    mine: true,
  ),
  ChatMessage(
    text: 'Great choice! Our designer has shared the first concepts.',
    time: '10:36 AM',
    mine: false,
  ),
  ChatMessage(
    text: 'Great! The logo looks amazing!',
    time: '10:40 AM',
    mine: true,
  ),
  ChatMessage(
    text: 'Your latest project update is ready to review.',
    time: '10:42 AM',
    mine: false,
  ),
];

/// The chat inside a conversation: header, message bubbles and a composer.
///
/// With a [repository] it loads and sends through the backend; without one
/// it shows [demoChatMessages] and keeps sent messages on the device.
class ConversationDetailScreen extends StatefulWidget {
  const ConversationDetailScreen({
    required this.conversation,
    this.repository,
    super.key,
  });

  final Conversation conversation;
  final MessagesRepository? repository;

  @override
  State<ConversationDetailScreen> createState() =>
      _ConversationDetailScreenState();
}

class _ConversationDetailScreenState extends State<ConversationDetailScreen> {
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  List<ChatMessage>? _messages;
  String? _error;
  bool _sending = false;

  bool get _live => widget.repository != null && widget.conversation.id != null;

  @override
  void initState() {
    super.initState();
    if (_live) {
      _load();
      // Team replies appear while the chat is open.
      _changes = widget.repository!
          .conversationChanges(widget.conversation.id!)
          .skip(1)
          .listen((_) => _load(), onError: (Object _) {});
      _watchTyping();
    } else {
      _messages = [...demoChatMessages];
      _firstSeen = _messages!.length;
    }
  }

  StreamSubscription<void>? _changes;

  /// How many messages were there when the chat opened; newer ones pop in.
  int _firstSeen = 1 << 30;

  // "Typing..." (Firestore chats only).
  StreamSubscription<DateTime?>? _typingSub;
  Timer? _typingClock;
  DateTime? _teamTypingAt;
  DateTime? _lastTypingSent;

  TypingStatus? get _typing => _live && widget.repository is TypingStatus
      ? widget.repository! as TypingStatus
      : null;

  bool get _teamIsTyping => isTypingFresh(_teamTypingAt, DateTime.now());

  void _watchTyping() {
    final typing = _typing;
    if (typing == null) return;
    _typingSub = typing.teamTypingAt(widget.conversation.id!).listen((at) {
      if (!mounted) return;
      final wasTyping = _teamIsTyping;
      setState(() => _teamTypingAt = at);
      if (!wasTyping && _teamIsTyping) _scrollToEnd();
    }, onError: (Object _) {});
    // Hides the dots once the team's last signal is too old.
    _typingClock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _teamTypingAt != null && !_teamIsTyping) {
        setState(() => _teamTypingAt = null);
      }
    });
    _controller.addListener(_onComposerChanged);
  }

  /// Lets the team know the customer is typing, at most every 3 seconds.
  void _onComposerChanged() {
    final typing = _typing;
    if (typing == null || _controller.text.trim().isEmpty) return;
    final now = DateTime.now();
    final last = _lastTypingSent;
    if (last != null && now.difference(last) < const Duration(seconds: 3)) {
      return;
    }
    _lastTypingSent = now;
    typing.markTyping(widget.conversation.id!);
  }

  Future<void> _load() async {
    try {
      final detail = await widget.repository!.detail(widget.conversation.id!);
      final me = widget.repository!.userId;
      if (!mounted) return;
      setState(() {
        _error = null;
        _messages = [
          for (final m in detail.messages)
            ChatMessage(
              text: m.body,
              time: formatChatTime(m.createdAt),
              mine: m.senderId == me,
              label: m.isAssistant
                  ? (m.senderName.isEmpty
                        ? 'Clicksone Assistant'
                        : m.senderName)
                  : null,
            ),
        ];
        if (_firstSeen == 1 << 30) _firstSeen = _messages!.length;
      });
      _scrollToEnd();
    } on Exception catch (error) {
      if (mounted) setState(() => _error = friendlyError(error));
    }
  }

  Future<void> _send() async {
    final body = _controller.text.trim();
    if (body.isEmpty || _sending) return;
    _controller.clear();
    if (!_live) {
      setState(() {
        _messages = [
          ..._messages!,
          ChatMessage(
            text: body,
            time: formatChatTime(DateTime.now()),
            mine: true,
          ),
        ];
      });
      _scrollToEnd();
      return;
    }
    setState(() => _sending = true);
    try {
      await widget.repository!.send(widget.conversation.id!, body);
      await _load();
    } on Exception catch (error) {
      if (mounted) showAppAlert(context, friendlyError(error));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  void dispose() {
    _changes?.cancel();
    _typingSub?.cancel();
    _typingClock?.cancel();
    _controller.removeListener(_onComposerChanged);
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    // White status bar icons on the purple header, in both modes.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: colors.background,
        body: Column(
          children: [
            MessagesHeader(
              padding: EdgeInsets.fromLTRB(
                16,
                MediaQuery.paddingOf(context).top + 12,
                16,
                18,
              ),
              child: Row(
                children: [
                  const HeaderBackButton(),
                  const SizedBox(width: 12),
                  LetterAvatar(
                    label: widget.conversation.avatarLabel,
                    color: widget.conversation.isTeam
                        ? clicksTeamAvatarColor
                        : null,
                    size: 42,
                    online: true,
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.conversation.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 200),
                          child: Text(
                            _teamIsTyping ? 'Typing...' : 'Online',
                            key: ValueKey(_teamIsTyping),
                            style: const TextStyle(
                              color: Color(0xFFE2DAFF),
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(child: _body(colors)),
            _Composer(
              controller: _controller,
              sending: _sending,
              onSend: _send,
              onAttach: () => showAppAlert(
                context,
                'Attachments are coming soon.',
                tone: AlertTone.info,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body(AppColors colors) {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: AppAlertBanner(message: _error!),
        ),
      );
    }
    final messages = _messages;
    if (messages == null) {
      return const LoadingView(label: 'Loading messages');
    }
    return ListView.builder(
      key: const ValueKey('chat-messages'),
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
      itemCount: messages.length + (_teamIsTyping ? 2 : 1),
      itemBuilder: (context, index) {
        if (index == 0) return const _DayChip(label: 'Today');
        if (index > messages.length) return const _TypingBubble();
        final bubble = _Bubble(message: messages[index - 1]);
        // Messages that arrive while the chat is open pop in.
        if (index - 1 < _firstSeen) return bubble;
        return PopIn(
          alignment: messages[index - 1].mine
              ? Alignment.bottomRight
              : Alignment.bottomLeft,
          child: bubble,
        );
      },
    );
  }
}

/// Three dots in a received bubble while the team is typing.
class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        key: const ValueKey('chat-typing'),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(18),
            topRight: Radius.circular(18),
            bottomRight: Radius.circular(18),
            bottomLeft: Radius.circular(5),
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF39206D).withValues(alpha: 0.06),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: LoadingDots(
          size: 7,
          color: colors.mutedText,
          semanticLabel: 'Clicks Team is typing',
        ),
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: context.colors.primarySoft,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: context.colors.mutedText,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final mine = message.mine;
    const radius = Radius.circular(18);
    const tail = Radius.circular(5);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: mine
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          if (message.label != null && !mine) ...[
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(
                message.label!,
                style: TextStyle(
                  color: colors.accentText,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 4),
          ],
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * 0.74,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                gradient: mine
                    ? const LinearGradient(
                        colors: [Color(0xFF6732FF), Color(0xFF8A5CFF)],
                      )
                    : null,
                color: mine ? null : colors.surface,
                borderRadius: BorderRadius.only(
                  topLeft: radius,
                  topRight: radius,
                  bottomLeft: mine ? radius : tail,
                  bottomRight: mine ? tail : radius,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(
                      0xFF39206D,
                    ).withValues(alpha: colors.isDark ? 0.0 : 0.06),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Text(
                message.text,
                style: TextStyle(
                  color: mine ? Colors.white : colors.text,
                  fontSize: 13,
                  height: 1.35,
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                message.time,
                style: TextStyle(color: colors.mutedText, fontSize: 9),
              ),
              if (mine) ...[
                const SizedBox(width: 3),
                Icon(AppIcons.read, size: 13, color: colors.accentText),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.sending,
    required this.onSend,
    required this.onAttach,
  });

  final TextEditingController controller;
  final bool sending;
  final VoidCallback onSend;
  final VoidCallback onAttach;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        boxShadow: const [
          BoxShadow(
            color: Color(0x140F0B1D),
            blurRadius: 16,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          // The attach and send buttons count as part of the field, so
          // sending keeps the keyboard open; a tap on the messages closes it.
          child: TextFieldTapRegion(
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Attach file',
                  onPressed: withSelectHaptic(onAttach),
                  style: IconButton.styleFrom(
                    backgroundColor: colors.primarySoft,
                  ),
                  icon: Icon(
                    AppIcons.attach,
                    color: colors.accentText,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    key: const ValueKey('chat-input'),
                    controller: controller,
                    onTapOutside: dismissKeyboard,
                    minLines: 1,
                    maxLines: 4,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => onSend(),
                    style: TextStyle(color: colors.text, fontSize: 13),
                    decoration: InputDecoration(
                      hintText: 'Type a message...',
                      hintStyle: TextStyle(
                        color: colors.mutedText,
                        fontSize: 13,
                      ),
                      filled: true,
                      fillColor: colors.field,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide(color: colors.primary),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  shape: const CircleBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: Ink(
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [Color(0xFF6732FF), Color(0xFF762BFF)],
                      ),
                    ),
                    child: InkWell(
                      key: const ValueKey('chat-send'),
                      onTap: sending ? null : withTapHaptic(onSend),
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: sending
                            ? const Center(
                                child: LoadingDots(
                                  color: Colors.white,
                                  size: 5,
                                  semanticLabel: 'Sending',
                                ),
                              )
                            : const Icon(
                                AppIcons.send,
                                color: Colors.white,
                                size: 19,
                              ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "10:42 AM" style time for a message.
String formatChatTime(DateTime time) {
  final local = time.toLocal();
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  return '$hour:$minute ${local.hour >= 12 ? 'PM' : 'AM'}';
}
