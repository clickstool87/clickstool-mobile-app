import 'dart:async';

import 'package:flutter/material.dart';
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
import '../../../shared/widgets/loading_dots.dart';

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
    final source = _remoteConversations ?? demoConversations;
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
      MaterialPageRoute<void>(
        builder: (_) => ConversationDetailScreen(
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
                controller: _searchController,
                onChanged: (value) {
                  setState(() => _query = value);
                  if (widget.repository != null) _loadConversations();
                },
                notifications: _notifications,
                onNotifications: _openNotifications,
              ),
              Expanded(
                child:
                    widget.repository != null &&
                        _remoteConversations == null &&
                        _error == null
                    ? const LoadingView(label: 'Loading your chats')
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
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                        itemCount: conversations.length,
                        separatorBuilder: (_, index) =>
                            const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final conversation = conversations[index];
                          return _ConversationRow(
                            conversation: conversation,
                            onTap: () => _openConversation(conversation),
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
    required this.controller,
    required this.onChanged,
    required this.notifications,
    required this.onNotifications,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final NotificationsController notifications;
  final VoidCallback onNotifications;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        20,
        MediaQuery.paddingOf(context).top + 18,
        20,
        22,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2F187A), Color(0xFF6732FF)],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Messages',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Stack(
                clipBehavior: Clip.none,
                children: [
                  IconButton(
                    onPressed: onNotifications,
                    tooltip: 'Notifications',
                    icon: const Icon(
                      AppIcons.notifications,
                      color: Colors.white,
                      size: 24,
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
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF5A6D),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFF6732FF)),
                          ),
                          child: Text(
                            '$unread',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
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
          const SizedBox(height: 13),
          TextField(
            key: const ValueKey('messages-search'),
            controller: controller,
            onChanged: onChanged,
            textInputAction: TextInputAction.search,
            style: TextStyle(color: context.colors.text, fontSize: 12),
            decoration: InputDecoration(
              hintText: 'Search conversations...',
              hintStyle: TextStyle(
                color: context.colors.mutedText,
                fontSize: 12,
              ),
              prefixIcon: Icon(
                AppIcons.search,
                color: context.colors.mutedText,
                size: 19,
              ),
              suffixIcon: controller.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () {
                        controller.clear();
                        onChanged('');
                      },
                      icon: const Icon(AppIcons.close, size: 17),
                    ),
              filled: true,
              fillColor: context.colors.surface.withValues(alpha: 0.96),
              contentPadding: const EdgeInsets.symmetric(vertical: 13),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: context.colors.surface),
              ),
            ),
          ),
        ],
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
      color: context.colors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              LetterAvatar(
                label: conversation.avatarLabel,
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
                            style: TextStyle(
                              color: context.colors.text,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          conversation.timestamp,
                          style: TextStyle(
                            color: context.colors.mutedText,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            conversation.preview,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: context.colors.mutedText,
                              fontSize: 11,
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
      constraints: const BoxConstraints(minWidth: 21),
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
