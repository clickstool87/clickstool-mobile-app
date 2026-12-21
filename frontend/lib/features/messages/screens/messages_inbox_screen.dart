import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/page_transitions.dart';
import 'package:flutter/services.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';

import '../../../app/theme.dart';
import '../data/messages_repository.dart';
import '../models/app_notification.dart';
import '../models/conversation.dart';
import '../widgets/messages_header.dart';
import 'conversation_detail_screen.dart';
import 'notifications_screen.dart';
import '../../../shared/widgets/app_alert.dart';
import '../../../shared/widgets/keyboard.dart';
import '../../../shared/widgets/motion.dart';

class MessagesInboxScreen extends StatefulWidget {
  const MessagesInboxScreen({
    this.onOpenProfile,
    this.repository,
    this.notifications,
    super.key,
  });

  final VoidCallback? onOpenProfile;
  final MessagesRepository? repository;

  /// Defaults to the app-wide [appNotifications].
  final NotificationsController? notifications;

  @override
  State<MessagesInboxScreen> createState() => _MessagesInboxScreenState();
}

class _MessagesInboxScreenState extends State<MessagesInboxScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  List<Conversation>? _remoteConversations;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.repository != null) {
      _loadConversations();
      // New order chats and team replies show up without reopening the app.
      _changes = widget.repository!.changes.listen(
        (_) => _loadConversations(),
        onError: (Object _) {},
      );
    }
  }

  StreamSubscription<void>? _changes;

  Future<void> _loadConversations() async {
    try {
      final items = await widget.repository!.list(search: _query);
      if (mounted) {
        setState(() {
          _remoteConversations = items;
          _error = null;
        });
      }
    } on Exception catch (error) {
      if (mounted) setState(() => _error = friendlyError(error));
    }
  }

  List<Conversation> get _filteredConversations {
    final query = _query.trim().toLowerCase();
    // Sample chats only in the offline demo (no backend); a signed-in user
    // only ever sees their own chats from Firebase.
    final source = widget.repository == null
        ? demoConversations
        : (_remoteConversations ?? const <Conversation>[]);
    if (query.isEmpty) return source;
    return source
        .where(
          (conversation) =>
              conversation.name.toLowerCase().contains(query) ||
              conversation.preview.toLowerCase().contains(query),
        )
        .toList();
  }

  @override
  void dispose() {
    _changes?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  NotificationsController get _notifications =>
      widget.notifications ?? appNotifications;

  Future<void> _openConversation(Conversation conversation) async {
    await Navigator.of(context).push(
      expandRoute<void>(
        context,
        (_) => ConversationDetailScreen(
          conversation: conversation,
          repository: widget.repository,
        ),
      ),
    );
    if (mounted && widget.repository != null) _loadConversations();
  }

  void _openNotifications() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NotificationsScreen(
          controller: _notifications,
          messagesRepository: widget.repository,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final conversations = _filteredConversations;
    // White status bar icons on the purple header, in both modes.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: context.colors.background,
        // The purple header runs up under the status bar (it adds the
        // status bar height to its own top padding).
        body: SafeArea(
          top: false,
          bottom: false,
          child: Column(
            children: [
              _MessagesHeader(
                notifications: _notifications,
                onNotifications: _openNotifications,
              ),
              _SearchField(
                controller: _searchController,
                onChanged: (value) {
                  setState(() => _query = value);
                  if (widget.repository != null) _loadConversations();
                },
              ),
              Expanded(
                child:
                    widget.repository != null &&
                        _remoteConversations == null &&
                        _error == null
                    ? const SkeletonList(label: 'Loading your chats')
                    : _error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: AppAlertBanner(message: _error!),
                        ),
                      )
                    : conversations.isEmpty
                    ? const _EmptyMessagesState()
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(0, 6, 0, 24),
                        itemCount: conversations.length,
                        // A thin line under the text, as in Figma.
                        separatorBuilder: (_, index) => Divider(
                          height: 1,
                          indent: 80,
                          endIndent: 20,
                          color: context.colors.border,
                        ),
                        itemBuilder: (context, index) {
                          final conversation = conversations[index];
                          return FadeSlideIn(
                            index: index,
                            child: _ConversationRow(
                              conversation: conversation,
                              onTap: () => _openConversation(conversation),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MessagesHeader extends StatelessWidget {
  const _MessagesHeader({
    required this.notifications,
    required this.onNotifications,
  });

  final NotificationsController notifications;
  final VoidCallback onNotifications;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        24,
        MediaQuery.paddingOf(context).top + 16,
        16,
        20,
      ),
      // Dark header with a straight bottom edge, as in Figma.
      decoration: const BoxDecoration(
        gradient: ClicksoneColors.pageHeaderGradient,
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Expanded(
                child: WordReveal(
                  'Messages',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Stack(
                clipBehavior: Clip.none,
                children: [
                  IconButton(
                    onPressed: onNotifications,
                    tooltip: 'Notifications',
                    // Rings once when a new notification arrives.
                    icon: ValueListenableBuilder<List<AppNotification>>(
                      valueListenable: notifications,
                      builder: (context, _, _) => ShakeOnIncrease(
                        trigger: notifications.unreadCount,
                        child: const Icon(
                          AppIcons.notifications,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 3,
                    right: 3,
                    child: ValueListenableBuilder<List<AppNotification>>(
                      valueListenable: notifications,
                      builder: (context, _, _) {
                        final unread = notifications.unreadCount;
                        if (unread == 0) return const SizedBox.shrink();
                        return Container(
                          constraints: const BoxConstraints(minWidth: 20),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 3,
                          ),
                          // Coral count badge, as in Figma.
                          decoration: BoxDecoration(
                            color: const Color(0xFFF0705A),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '$unread',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Search box under the header (Figma: white field on the light page).
class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: context.colors.border, width: 1.2),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
      child: TextField(
        key: const ValueKey('messages-search'),
        controller: controller,
        onTapOutside: dismissKeyboard,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        style: TextStyle(color: context.colors.text, fontSize: 14),
        decoration: InputDecoration(
          hintText: 'Search conversations...',
          hintStyle: TextStyle(color: context.colors.mutedText, fontSize: 14),
          prefixIcon: Icon(
            AppIcons.search,
            color: context.colors.mutedText,
            size: 20,
          ),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                  icon: const Icon(AppIcons.close, size: 18),
                ),
          filled: true,
          fillColor: context.colors.surface,
          contentPadding: const EdgeInsets.symmetric(vertical: 13),
          border: border,
          enabledBorder: border,
          focusedBorder: border.copyWith(
            borderSide: BorderSide(color: context.colors.primary, width: 1.4),
          ),
        ),
      ),
    );
  }
}

class _ConversationRow extends StatelessWidget {
  const _ConversationRow({required this.conversation, required this.onTap});

  final Conversation conversation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Row(
            children: [
              LetterAvatar(
                label: conversation.avatarLabel,
                size: 48,
                online: true,
                color: conversation.isTeam ? clicksTeamAvatarColor : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            conversation.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: context.colors.text,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          conversation.timestamp,
                          style: TextStyle(
                            color: context.colors.mutedText,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            conversation.preview,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: context.colors.text.withValues(
                                alpha: 0.75,
                              ),
                              fontSize: 13,
                            ),
                          ),
                        ),
                        if (conversation.unreadCount > 0) ...[
                          const SizedBox(width: 8),
                          _UnreadCount(count: conversation.unreadCount),
                        ],
                      ],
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

class _UnreadCount extends StatelessWidget {
  const _UnreadCount({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 22),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: ClicksoneColors.purple,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        '$count',
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _EmptyMessagesState extends StatelessWidget {
  const _EmptyMessagesState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: context.colors.primarySoft,
                shape: BoxShape.circle,
              ),
              child: Icon(
                AppIcons.chat,
                color: context.colors.accentText,
                size: 28,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'No conversations found',
              style: TextStyle(
                color: context.colors.text,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Try searching for a different name or keyword.',
              textAlign: TextAlign.center,
              style: TextStyle(color: context.colors.mutedText, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}
