import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../data/chat_attachments.dart';
import '../data/message_reactions.dart';
import '../data/messages_repository.dart';
import '../data/typing_status.dart';
import '../models/conversation.dart';
import '../widgets/chat_attachment_widgets.dart';
import '../widgets/message_reactions.dart';
import '../widgets/offer_card.dart';
import '../widgets/offer_order_sheet.dart';
import '../data/chat_offers.dart';
import '../../orders/models/service_order.dart';
import '../../orders/screens/order_payment_screen.dart';
import '../models/chat_offer.dart';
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
    this.attachment,
    this.loadAttachment,
    this.pending = false,
    this.id,
    this.reactions = const {},
    this.offerId,
  });

  /// A custom offer from the Clicks Team this message carries.
  final String? offerId;

  /// The message's id in the chat, when it has one (for reactions).
  final String? id;

  /// Emoji reactions by user id.
  final Map<String, String> reactions;

  final String text;
  final String time;
  final bool mine;

  /// A photo or file in this message, with how to get its bytes.
  final MessageAttachment? attachment;
  final AttachmentLoader? loadAttachment;

  /// Still being sent.
  final bool pending;

  /// The text to show: none when it only names the attachment.
  String get visibleText =>
      attachment != null && text == attachment!.fallbackText ? '' : text;

  /// Sender name shown above the bubble, e.g. "Clicksone Assistant".
  final String? label;

  ChatMessage copyWith({Map<String, String>? reactions}) => ChatMessage(
    id: id,
    text: text,
    time: time,
    mine: mine,
    label: label,
    attachment: attachment,
    loadAttachment: loadAttachment,
    pending: pending,
    reactions: reactions ?? this.reactions,
    offerId: offerId,
  );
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
      _watchOffers();
    } else {
      _messages = [...demoChatMessages];
      _firstSeen = _messages!.length;
    }
  }

  StreamSubscription<void>? _changes;

  // The team's custom offers in this chat (Firestore chats only).
  StreamSubscription<List<ChatOffer>>? _offersSub;
  Map<String, ChatOffer> _offers = const {};

  // The orders accepted offers made, by offer id.
  StreamSubscription<List<ServiceOrder>>? _ordersSub;
  Map<String, ServiceOrder> _orders = const {};
  bool _ordersLoaded = false;
  final _answering = <String>{};

  void _watchOffers() {
    final repository = widget.repository;
    if (repository is! OfferChat) return;
    _offersSub = (repository as OfferChat).offers().listen((offers) {
      if (mounted) setState(() => _offers = {for (final o in offers) o.id: o});
    }, onError: (Object _) {});
    _ordersSub = (repository as OfferChat).orders.watchMine().listen((orders) {
      if (!mounted) return;
      setState(() {
        _orders = {for (final o in orders) o.id: o};
        _ordersLoaded = true;
      });
    }, onError: (Object _) {});
  }

  /// Opens the payment of an accepted offer's order.
  Future<void> _payOffer(ChatOffer offer) async {
    final repository = widget.repository;
    if (repository is! OfferChat) return;
    final chat = repository as OfferChat;
    setState(() => _answering.add(offer.id));
    try {
      if (_orders[offer.id] == null) await chat.ensureOfferOrder(offer);
      if (!mounted) return;
      await openOrderPayment(
        context,
        orderId: offer.id,
        initial: _orders[offer.id],
        repository: chat.orders,
      );
    } on Exception {
      if (mounted) {
        showAppAlert(context, 'Could not open the payment. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _answering.remove(offer.id));
    }
  }

  /// The accepted offer is still to be paid. Offers accepted before orders
  /// were made automatically have no order yet.
  bool _offerAwaitsPayment(ChatOffer offer) =>
      offer.status == OfferStatus.accepted &&
      _ordersLoaded &&
      (_orders[offer.id]?.awaitsPayment ?? true);

  /// Accept or decline, after an "are you sure" so a slip does not count.
  Future<void> _answerOffer(ChatOffer offer, {required bool accept}) async {
    final repository = widget.repository;
    if (repository is! OfferChat) return;
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(accept ? 'Accept this offer?' : 'Decline this offer?'),
        content: Text(
          accept
              ? '${offer.serviceTitle} for ${offer.priceLabel}, '
                    '${offer.deliveryLabel.toLowerCase()}. The Clicks Team '
                    'starts once your payment is confirmed.'
              : 'The Clicks Team will see that you declined '
                    '${offer.serviceTitle}. You can still chat with them.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Not now'),
          ),
          FilledButton(
            key: const ValueKey('offer-answer-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(accept ? 'Accept offer' : 'Decline offer'),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    setState(() => _answering.add(offer.id));
    try {
      await (repository as OfferChat).answerOffer(offer, accept: accept);
      if (mounted) {
        showAppAlert(
          context,
          accept
              ? 'Offer accepted. Your order is waiting for payment.'
              : 'Offer declined.',
          tone: AlertTone.success,
        );
      }
    } on Exception {
      if (mounted) {
        showAppAlert(context, 'Could not send your answer. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _answering.remove(offer.id));
    }
  }

  Widget _offerMessage(ChatMessage message, ChatOffer? offer) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 6),
            child: Text(
              "Clicks Team · Here's your custom offer",
              style: TextStyle(
                color: colors.accentText,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (offer == null)
            _Bubble(message: message, myId: _myId)
          else
            OfferCard(
              offer: offer,
              maxWidth: MediaQuery.sizeOf(context).width * 0.86,
              pendingLabel: 'Waiting for your answer',
              busy: _answering.contains(offer.id),
              actions: [
                OutlinedButton(
                  key: ValueKey('decline-${offer.id}'),
                  onPressed: () => _answerOffer(offer, accept: false),
                  child: const Text('Decline'),
                ),
                FilledButton(
                  key: ValueKey('accept-${offer.id}'),
                  onPressed: () => _answerOffer(offer, accept: true),
                  child: const Text('Accept'),
                ),
              ],
              doneActions: [
                if (offer.status == OfferStatus.accepted)
                  TextButton.icon(
                    key: ValueKey('view-order-${offer.id}'),
                    onPressed: () => showOfferOrder(
                      context,
                      offer,
                      order: _orders[offer.id],
                    ),
                    icon: const Icon(Icons.receipt_long_outlined, size: 18),
                    label: const Text('View order'),
                  ),
                if (_offerAwaitsPayment(offer))
                  FilledButton(
                    key: ValueKey('pay-${offer.id}'),
                    onPressed: () => _payOffer(offer),
                    child: Text('Pay ${offer.priceLabel}'),
                  ),
              ],
            ),
          Padding(
            padding: const EdgeInsets.only(left: 4, top: 4),
            child: Text(
              message.time,
              style: TextStyle(color: colors.mutedText, fontSize: 9),
            ),
          ),
        ],
      ),
    );
  }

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
      final files = widget.repository is AttachmentChat
          ? widget.repository! as AttachmentChat
          : null;
      final conversationId = widget.conversation.id!;
      if (!mounted) return;
      setState(() {
        _error = null;
        _messages = [
          for (final m in detail.messages)
            ChatMessage(
              id: m.id,
              offerId: m.offerId,
              reactions: m.reactions,
              text: m.body,
              time: formatChatTime(m.createdAt),
              mine: m.senderId == me,
              attachment: m.attachment,
              loadAttachment: m.attachment == null || files == null
                  ? null
                  : () => files.attachmentBytes(conversationId, m.attachment!),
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

  /// Photos and files picked but not sent: shown above the message box
  /// so a wrong pick can be removed before Send.
  final _staged = <PickedAttachment>[];

  /// Sends what was picked (each as its own message) and then the text.
  Future<void> _send() async {
    final body = _controller.text.trim();
    if ((body.isEmpty && _staged.isEmpty) || _sending) return;
    final files = [..._staged];
    _controller.clear();
    setState(_staged.clear);
    if (files.isNotEmpty) await _sendFiles(files);
    if (body.isEmpty) return;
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

  /// Opens the picker; the picked photos and files wait in the tray.
  Future<void> _attach() async {
    final repository = widget.repository;
    if (_live && repository is! AttachmentChat) {
      showAppAlert(
        context,
        'Photos and files can be sent once you are signed in with your '
        'Clicksone account.',
        tone: AlertTone.info,
      );
      return;
    }
    final room = maxPickedAttachments - _staged.length;
    if (room <= 0) return;
    final PickedFiles picked;
    try {
      picked = await pickChatAttachments(context, limit: room);
    } on Exception {
      if (mounted) {
        showAppAlert(
          context,
          'Could not open your photos or files. Check that Clicksone is '
          'allowed to use them in Settings.',
        );
      }
      return;
    }
    if (!mounted) return;
    final tooBig = picked.tooBigMessage;
    if (tooBig != null) showAppAlert(context, tooBig);
    if (picked.files.isEmpty) return;
    setState(() => _staged.addAll(picked.files.take(room)));
  }

  Future<void> _sendFiles(List<PickedAttachment> files) async {
    final repository = widget.repository;
    final previews = [
      for (final (i, picked) in files.indexed)
        ChatMessage(
          text: picked.isImage ? 'Photo' : 'File: ${picked.name}',
          time: formatChatTime(DateTime.now()),
          mine: true,
          attachment: MessageAttachment(
            id: 'local-${DateTime.now().microsecondsSinceEpoch}-$i',
            name: picked.name,
            mime: picked.mime,
            size: picked.bytes.length,
            parts: 1,
            isImage: picked.isImage,
          ),
          loadAttachment: () async => picked.bytes,
          pending: _live,
        ),
    ];
    setState(() => _messages = [...?_messages, ...previews]);
    _scrollToEnd();
    if (!_live) return;
    setState(() => _sending = true);
    final failed = <PickedAttachment>[];
    for (final picked in files) {
      try {
        await (repository! as AttachmentChat).sendAttachment(
          widget.conversation.id!,
          name: picked.name,
          mime: picked.mime,
          bytes: Uint8List.fromList(picked.bytes),
          isImage: picked.isImage,
        );
      } on Exception {
        failed.add(picked);
      }
    }
    await _load();
    if (!mounted) return;
    setState(() => _sending = false);
    if (failed.isEmpty) return;
    // Kept in the tray so they can be sent again.
    setState(() => _staged.insertAll(0, failed));
    showAppAlert(
      context,
      failed.length == 1
          ? 'Could not send ${failed.first.isImage ? 'the photo' : failed.first.name}. '
                'Tap Send to try again.'
          : 'Could not send ${failed.length} files. Tap Send to try again.',
    );
  }

  /// Who "I" am for reactions: the signed-in user, or "me" in the demo.
  String get _myId => widget.repository?.userId ?? 'me';

  /// Sets or removes my reaction; shown at once, then saved.
  Future<void> _react(int index, String? emoji) async {
    final messages = _messages;
    if (messages == null || index >= messages.length) return;
    final old = messages[index];
    final reactions = {...old.reactions};
    if (emoji == null) {
      reactions.remove(_myId);
    } else {
      reactions[_myId] = emoji;
    }
    setState(() {
      _messages = [...messages]..[index] = old.copyWith(reactions: reactions);
    });
    final repository = widget.repository;
    final id = old.id;
    if (!_live || repository is! ReactsToMessages || id == null) return;
    try {
      await (repository as ReactsToMessages).react(
        widget.conversation.id!,
        id,
        emoji,
      );
    } on Exception {
      if (!mounted) return;
      showAppAlert(context, 'Could not add the reaction. Please try again.');
      await _load();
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
    _offersSub?.cancel();
    _ordersSub?.cancel();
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
              onAttach: _attach,
              staged: _staged,
              onRemoveStaged: (i) => setState(() => _staged.removeAt(i)),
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
        final message = messages[index - 1];
        final offerId = message.offerId;
        if (offerId != null) {
          return _offerMessage(message, _offers[offerId]);
        }
        final canReact = !message.pending && (!_live || message.id != null);
        final bubble = _Bubble(
          message: message,
          myId: _myId,
          onReact: canReact ? (emoji) => _react(index - 1, emoji) : null,
        );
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
          border: colors.edgeBorder,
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
  const _Bubble({required this.message, required this.myId, this.onReact});

  final ChatMessage message;
  final String myId;

  /// Sets my reaction (null removes it); null when this message can't
  /// get reactions yet (still sending).
  final ValueChanged<String?>? onReact;

  void _openMenu(BuildContext anchor) {
    final react = onReact;
    if (react == null) return;
    final attachment = message.attachment;
    final load = message.loadAttachment;
    HapticFeedback.selectionClick();
    showReactionMenu(
      anchor,
      current: message.reactions[myId],
      onPick: react,
      actions: attachment == null || load == null
          ? const []
          : attachmentMenuActions(anchor, attachment, load),
    );
  }

  Widget _content(AppColors colors, VoidCallback? onLongPress) {
    final text = message.visibleText;
    final textWidget = Text(
      text,
      style: TextStyle(
        color: message.mine ? Colors.white : colors.text,
        fontSize: 13,
        height: 1.35,
      ),
    );
    final attachment = message.attachment;
    final load = message.loadAttachment;
    if (attachment == null) return textWidget;
    final Widget file;
    if (load == null) {
      // An attachment this chat can't fetch (e.g. offline): just its name.
      file = Text(
        attachment.fallbackText,
        style: TextStyle(
          color: message.mine ? Colors.white : colors.text,
          fontSize: 13,
        ),
      );
    } else if (attachment.isImage) {
      file = ChatPhoto(
        key: ValueKey('photo-${attachment.id}'),
        attachment: attachment,
        load: load,
        pending: message.pending,
        onLongPress: onLongPress,
      );
    } else {
      file = ChatFileCard(
        key: ValueKey('file-${attachment.id}'),
        attachment: attachment,
        load: load,
        mine: message.mine,
        pending: message.pending,
        onLongPress: onLongPress,
      );
    }
    if (text.isEmpty) return file;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        file,
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 8, 6, 4),
          child: textWidget,
        ),
      ],
    );
  }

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
          Builder(
            builder: (anchor) => GestureDetector(
              key: message.id == null ? null : ValueKey('bubble-${message.id}'),
              onLongPress: onReact == null ? null : () => _openMenu(anchor),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(context).width * 0.74,
                ),
                child: Container(
                  padding: message.attachment?.isImage == true
                      ? const EdgeInsets.all(4)
                      : const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                  decoration: BoxDecoration(
                    gradient: mine
                        ? const LinearGradient(
                            colors: [Color(0xFF6732FF), Color(0xFF8A5CFF)],
                          )
                        : null,
                    color: mine ? null : colors.surface,
                    border: mine ? null : colors.edgeBorder,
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
                  child: _content(
                    colors,
                    onReact == null ? null : () => _openMenu(anchor),
                  ),
                ),
              ),
            ),
          ),
          if (message.reactions.isNotEmpty)
            Transform.translate(
              offset: const Offset(0, -6),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Builder(
                  builder: (anchor) => ReactionChips(
                    key: message.id == null
                        ? null
                        : ValueKey('reactions-${message.id}'),
                    reactions: message.reactions,
                    myId: myId,
                    onTap: onReact == null ? null : () => _openMenu(anchor),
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
    this.staged = const [],
    this.onRemoveStaged,
  });

  final TextEditingController controller;
  final bool sending;
  final VoidCallback onSend;
  final VoidCallback onAttach;

  /// Picked photos and files waiting for Send.
  final List<PickedAttachment> staged;
  final ValueChanged<int>? onRemoveStaged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: colors.isDark
            ? Border(top: BorderSide(color: colors.edge))
            : null,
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
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (staged.isNotEmpty) ...[
                  AttachmentTray(
                    files: staged,
                    onRemove: (i) => onRemoveStaged?.call(i),
                    onAdd: staged.length < maxPickedAttachments
                        ? onAttach
                        : null,
                  ),
                  const SizedBox(height: 8),
                ],
                Row(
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
                          hintText: staged.isEmpty
                              ? 'Type a message...'
                              : 'Add a message or tap Send',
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
