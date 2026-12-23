import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../features/messages/widgets/chat_attachment_widgets.dart';
import '../../features/messages/widgets/message_reactions.dart';
import '../data/csr_models.dart';
import '../data/csr_repository.dart';
import 'csr_shell.dart';
import 'csr_widgets.dart';

/// All client chats on the left, the open one on the right (one at a time
/// on a phone).
class InboxPage extends StatefulWidget {
  const InboxPage({
    required this.data,
    required this.repository,
    required this.selected,
    required this.onSelect,
    required this.onSetStatus,
    super.key,
  });

  final CsrData data;
  final CsrRepository repository;
  final String? selected;
  final ValueChanged<String?> onSelect;
  final void Function(CsrOrder order, OrderStatus status) onSetStatus;

  @override
  State<InboxPage> createState() => _InboxPageState();
}

class _InboxPageState extends State<InboxPage> {
  String _search = '';

  List<CsrConversation> get _visible {
    final query = _search.trim().toLowerCase();
    return [
      for (final chat in widget.data.conversations)
        if (query.isEmpty ||
            '${widget.data.chatLabel(chat)} ${chat.title} '
                    '${chat.lastMessage}'
                .toLowerCase()
                .contains(query))
          chat,
    ];
  }

  CsrConversation? get _open {
    for (final chat in widget.data.conversations) {
      if (chat.id == widget.selected) return chat;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final open = _open;
    final list = _ChatList(
      chats: _visible,
      data: widget.data,
      selected: widget.selected,
      onSearch: (text) => setState(() => _search = text),
      onSelect: widget.onSelect,
    );
    if (!wide) {
      return open == null
          ? list
          : _Thread(
              key: ValueKey(open.id),
              chat: open,
              data: widget.data,
              repository: widget.repository,
              onBack: () => widget.onSelect(null),
              onSetStatus: widget.onSetStatus,
            );
    }
    return Row(
      children: [
        SizedBox(width: 360, child: list),
        const VerticalDivider(width: 1, color: Color(0xFFEDE8F8)),
        Expanded(
          child: open == null
              ? const EmptyNote('Choose a chat to read and reply.')
              : _Thread(
                  key: ValueKey(open.id),
                  chat: open,
                  data: widget.data,
                  repository: widget.repository,
                  onSetStatus: widget.onSetStatus,
                ),
        ),
      ],
    );
  }
}

class _ChatList extends StatelessWidget {
  const _ChatList({
    required this.chats,
    required this.data,
    required this.selected,
    required this.onSearch,
    required this.onSelect,
  });

  final List<CsrConversation> chats;
  final CsrData data;
  final String? selected;
  final ValueChanged<String> onSearch;
  final ValueChanged<String?> onSelect;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Colors.white,
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
          child: TextField(
            key: const ValueKey('inbox-search'),
            onChanged: onSearch,
            decoration: const InputDecoration(
              hintText: 'Search clients or messages',
              prefixIcon: Icon(Icons.search),
              isDense: true,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: chats.isEmpty
              ? const EmptyNote('No chats here.')
              : ListView.builder(
                  itemCount: chats.length,
                  itemBuilder: (context, i) {
                    final chat = chats[i];
                    final client = data.client(chat.userId);
                    final unread = chat.unreadForTeam > 0;
                    return Material(
                      color: chat.id == selected
                          ? ClicksoneColors.purpleSoft
                          : Colors.transparent,
                      child: ListTile(
                        key: ValueKey('chat-${chat.id}'),
                        onTap: () => onSelect(chat.id),
                        leading: Avatar(client),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                data.chatLabel(chat),
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: unread
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                ),
                              ),
                            ),
                            Text(
                              timeAgo(chat.lastMessageAt),
                              style: const TextStyle(
                                color: ClicksoneColors.mutedText,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        subtitle: Text(
                          chat.clientTyping
                              ? 'Typing...'
                              : '${chat.lastFromTeam ? 'You: ' : ''}${chat.lastMessage}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: chat.clientTyping
                                ? ClicksoneColors.purple
                                : null,
                            fontWeight: unread ? FontWeight.w600 : null,
                          ),
                        ),
                        trailing: unread
                            ? Badge(label: Text('${chat.unreadForTeam}'))
                            : null,
                      ),
                    );
                  },
                ),
        ),
      ],
    ),
  );
}

class _Thread extends StatefulWidget {
  const _Thread({
    required this.chat,
    required this.data,
    required this.repository,
    required this.onSetStatus,
    this.onBack,
    super.key,
  });

  final CsrConversation chat;
  final CsrData data;
  final CsrRepository repository;
  final VoidCallback? onBack;
  final void Function(CsrOrder order, OrderStatus status) onSetStatus;

  @override
  State<_Thread> createState() => _ThreadState();
}

class _ThreadState extends State<_Thread> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  late final Stream<List<CsrMessage>> _messages = widget.repository.messages(
    widget.chat.id,
  );
  bool _sending = false;

  /// Photos and files picked but not sent: shown above the reply box so a
  /// wrong pick can be removed before Send.
  final _staged = <PickedAttachment>[];

  /// Photos and files being uploaded, shown at the end of the chat.
  final _uploading = <PickedAttachment>[];

  @override
  void initState() {
    super.initState();
    _markRead();
  }

  @override
  void didUpdateWidget(_Thread old) {
    super.didUpdateWidget(old);
    _markRead();
  }

  void _markRead() {
    if (widget.chat.unreadForTeam > 0) {
      unawaited(widget.repository.markRead(widget.chat.id).catchError((_) {}));
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Sends the picked photos and files (one message each), then the text.
  Future<void> _send() async {
    final text = _text.text.trim();
    if ((text.isEmpty && _staged.isEmpty) || _sending) return;
    final files = [..._staged];
    setState(() {
      _sending = true;
      _staged.clear();
      _uploading.addAll(files);
    });
    _toBottom();
    final failed = <PickedAttachment>[];
    for (final file in files) {
      try {
        await widget.repository.sendAttachment(
          widget.chat,
          name: file.name,
          mime: file.mime,
          bytes: Uint8List.fromList(file.bytes),
          isImage: file.isImage,
        );
      } on Exception {
        failed.add(file);
      }
      if (mounted) setState(() => _uploading.remove(file));
    }
    var textFailed = false;
    if (text.isNotEmpty) {
      try {
        await widget.repository.reply(widget.chat, text);
        _text.clear();
      } on Exception {
        textFailed = true;
      }
    }
    if (!mounted) return;
    setState(() {
      _sending = false;
      _staged.insertAll(0, failed);
    });
    if (failed.isNotEmpty || textFailed) {
      _say(
        failed.isEmpty
            ? 'Could not send. Please try again.'
            : 'Could not send ${failed.length == 1 ? failed.first.name : '${failed.length} files'}. '
                  'They are still above the reply box: click Send to try again.',
      );
    }
  }

  Future<void> _attach() async {
    final room = maxPickedAttachments - _staged.length;
    if (room <= 0 || _sending) return;
    final PickedFiles picked;
    try {
      picked = await pickChatAttachments(context, limit: room);
    } on Exception {
      _say('Could not open your files. Please try again.');
      return;
    }
    if (!mounted) return;
    final tooBig = picked.tooBigMessage;
    if (tooBig != null) _say(tooBig);
    if (picked.files.isNotEmpty) {
      setState(() => _staged.addAll(picked.files.take(room)));
    }
  }

  Future<void> _react(String messageId, String? emoji) async {
    try {
      await widget.repository.react(widget.chat.id, messageId, emoji);
    } on Exception {
      _say('Could not add the reaction. Please try again.');
    }
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final client = widget.data.client(widget.chat.userId);
    final order = widget.data.order(widget.chat.orderId);
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
          color: Colors.white,
          child: Row(
            children: [
              if (widget.onBack != null)
                IconButton(
                  tooltip: 'Back to chats',
                  onPressed: widget.onBack,
                  icon: const Icon(Icons.arrow_back),
                ),
              Avatar(client),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.data.chatLabel(widget.chat),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      widget.chat.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: ClicksoneColors.mutedText,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (order != null)
                StatusMenu(
                  order: order,
                  onChanged: (status) => widget.onSetStatus(order, status),
                ),
            ],
          ),
        ),
        const Divider(height: 1, color: Color(0xFFEDE8F8)),
        Expanded(
          child: StreamBuilder<List<CsrMessage>>(
            stream: _messages,
            builder: (context, snapshot) {
              final messages = snapshot.data;
              if (messages == null) {
                return const Center(child: CircularProgressIndicator());
              }
              _toBottom();
              return ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.all(20),
                itemCount:
                    messages.length +
                    _uploading.length +
                    (widget.chat.clientTyping ? 1 : 0),
                itemBuilder: (context, i) {
                  if (i >= messages.length &&
                      i < messages.length + _uploading.length) {
                    final file = _uploading[i - messages.length];
                    final local = MessageAttachment(
                      id: 'local-${file.hashCode}',
                      name: file.name,
                      mime: file.mime,
                      size: file.bytes.length,
                      parts: 1,
                      isImage: file.isImage,
                    );
                    return _Bubble(
                      text: '',
                      fromTeam: true,
                      time: 'Sending',
                      attachment: local,
                      load: () async => file.bytes,
                      pending: true,
                    );
                  }
                  if (i == messages.length + _uploading.length) {
                    return const _Bubble(
                      text: 'Typing...',
                      fromTeam: false,
                      time: '',
                      faded: true,
                    );
                  }
                  final message = messages[i];
                  final attachment = message.attachment;
                  return _Bubble(
                    key: ValueKey('csr-message-${message.id}'),
                    text: message.visibleText,
                    fromTeam: message.fromTeam,
                    time: timeAgo(message.at),
                    reactions: message.reactions,
                    myId: widget.repository.memberId,
                    onReact: (emoji) => _react(message.id, emoji),
                    attachment: attachment,
                    load: attachment == null
                        ? null
                        : () => widget.repository.attachmentBytes(
                            widget.chat.id,
                            attachment,
                          ),
                  );
                },
              );
            },
          ),
        ),
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 10, 12, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_staged.isNotEmpty) ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: AttachmentTray(
                    files: _staged,
                    onRemove: (i) => setState(() => _staged.removeAt(i)),
                    onAdd: _staged.length < maxPickedAttachments && !_sending
                        ? _attach
                        : null,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Row(
                children: [
                  IconButton(
                    key: const ValueKey('reply-attach'),
                    tooltip: 'Attach photos or files',
                    onPressed: _sending ? null : _attach,
                    icon: const Icon(
                      Icons.attach_file,
                      color: ClicksoneColors.purple,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: TextField(
                      key: const ValueKey('reply-field'),
                      controller: _text,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onChanged: (_) =>
                          unawaited(widget.repository.typing(widget.chat.id)),
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: _staged.isEmpty
                            ? 'Reply as Clicks Team…'
                            : 'Add a message or click Send',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  IconButton.filled(
                    key: const ValueKey('reply-send'),
                    tooltip: 'Send',
                    onPressed: _sending ? null : _send,
                    icon: _sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.text,
    required this.fromTeam,
    required this.time,
    this.faded = false,
    this.attachment,
    this.load,
    this.pending = false,
    this.reactions = const {},
    this.myId,
    this.onReact,
    super.key,
  });

  /// Emoji reactions by user id, and this team member's id.
  final Map<String, String> reactions;
  final String? myId;

  /// Sets this team member's reaction (null removes it).
  final ValueChanged<String?>? onReact;

  void _openMenu(BuildContext anchor) {
    final react = onReact;
    if (react == null) return;
    final file = attachment;
    final loader = load;
    showReactionMenu(
      anchor,
      current: reactions[myId],
      onPick: react,
      actions: file == null || loader == null
          ? const []
          : attachmentMenuActions(anchor, file, loader),
    );
  }

  final String text;
  final bool fromTeam;
  final String time;
  final bool faded;

  /// A photo or file in the message, and how to get its bytes.
  final MessageAttachment? attachment;
  final AttachmentLoader? load;

  /// Still uploading.
  final bool pending;

  Widget? _attachmentView(VoidCallback? onLongPress) {
    final file = attachment;
    final loader = load;
    if (file == null) return null;
    if (loader == null) {
      return Text(
        file.fallbackText,
        style: TextStyle(color: fromTeam ? Colors.white : ClicksoneColors.text),
      );
    }
    return file.isImage
        ? ChatPhoto(
            key: ValueKey('csr-photo-${file.id}'),
            attachment: file,
            load: loader,
            pending: pending,
            onLongPress: onLongPress,
          )
        : ChatFileCard(
            key: ValueKey('csr-file-${file.id}'),
            attachment: file,
            load: loader,
            mine: fromTeam,
            pending: pending,
            onLongPress: onLongPress,
          );
  }

  @override
  Widget build(BuildContext context) {
    final bubble = Builder(
      builder: (anchor) => GestureDetector(
        onLongPress: onReact == null ? null : () => _openMenu(anchor),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 460),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
          decoration: BoxDecoration(
            color: fromTeam ? ClicksoneColors.purple : Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(fromTeam ? 16 : 4),
              bottomRight: Radius.circular(fromTeam ? 4 : 16),
            ),
            border: fromTeam
                ? null
                : Border.all(color: const Color(0xFFEDE8F8)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              ?_attachmentView(
                onReact == null ? null : () => _openMenu(anchor),
              ),
              if (attachment != null && text.isNotEmpty)
                const SizedBox(height: 6),
              if (text.isNotEmpty || attachment == null)
                Text(
                  text,
                  style: TextStyle(
                    color: fromTeam
                        ? Colors.white
                        : (faded
                              ? ClicksoneColors.mutedText
                              : ClicksoneColors.text),
                    fontStyle: faded ? FontStyle.italic : null,
                  ),
                ),
              if (time.isNotEmpty)
                Text(
                  fromTeam ? 'Clicks Team · $time' : time,
                  style: TextStyle(
                    fontSize: 10,
                    color: fromTeam
                        ? Colors.white.withValues(alpha: 0.7)
                        : ClicksoneColors.mutedText,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    // A small react button beside each message, for mouse users.
    final reactButton = onReact == null
        ? null
        : Builder(
            builder: (anchor) => IconButton(
              key: key is ValueKey<String>
                  ? ValueKey('react-${(key! as ValueKey<String>).value}')
                  : null,
              tooltip: 'React',
              visualDensity: VisualDensity.compact,
              iconSize: 18,
              color: ClicksoneColors.mutedText,
              onPressed: () => _openMenu(anchor),
              icon: const Icon(Icons.add_reaction_outlined),
            ),
          );
    return Align(
      alignment: fromTeam ? Alignment.centerRight : Alignment.centerLeft,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        builder: (context, t, child) => Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 8 * (1 - t)),
            child: child,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: fromTeam
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (fromTeam) ?reactButton,
                  Flexible(child: bubble),
                  if (!fromTeam) ?reactButton,
                ],
              ),
              if (reactions.isNotEmpty)
                Transform.translate(
                  offset: const Offset(0, -4),
                  child: Padding(
                    padding: EdgeInsets.only(
                      left: fromTeam ? 0 : 10,
                      right: fromTeam ? 10 : 0,
                    ),
                    child: Builder(
                      builder: (anchor) => ReactionChips(
                        reactions: reactions,
                        myId: myId,
                        onTap: onReact == null ? null : () => _openMenu(anchor),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
