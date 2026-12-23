import 'package:flutter/material.dart';
import '../../../core/theme/page_transitions.dart';
import 'package:flutter/services.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../data/messages_repository.dart';
import '../../orders/data/orders_repository.dart';
import '../../orders/screens/order_detail_screen.dart';
import '../models/app_notification.dart';
import '../models/conversation.dart';
import '../widgets/messages_header.dart';
import 'conversation_detail_screen.dart';
import '../../../shared/widgets/app_alert.dart';
import '../../../shared/widgets/motion.dart';

/// Opened from the bell on Messages. Tapping a notification marks it read;
/// a message notification also opens the chat.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({
    required this.controller,
    this.messagesRepository,
    super.key,
  });

  final NotificationsController controller;

  /// When signed in, message notifications open the live Clicks Team chat.
  final MessagesRepository? messagesRepository;

  Future<void> _open(BuildContext context, AppNotification notification) async {
    controller.markRead(notification.id);
    final orderId = notification.orderId;
    if (orderId != null) {
      final orders = OrdersRepository.current();
      Navigator.of(context).push(
        expandRoute<void>(
          context,
          (_) => OrderDetailScreen(
            orderId: orderId,
            repository: orders,
            messagesRepository: messagesRepository,
          ),
        ),
      );
      return;
    }
    if (notification.kind != NotificationKind.message) return;
    final repository = messagesRepository;
    var conversation = demoConversations.first;
    if (repository != null) {
      try {
        final live = await repository.list();
        if (live.isNotEmpty) conversation = live.first;
      } on Exception catch (error) {
        if (!context.mounted) return;
        showAppAlert(context, friendlyError(error));
        return;
      }
    }
    if (!context.mounted) return;
    Navigator.of(context).push(
      expandRoute<void>(
        context,
        (_) => ConversationDetailScreen(
          conversation: conversation,
          repository: conversation.isDemo ? null : repository,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    // White status bar icons on the purple header, in both modes.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: colors.background,
        body: ValueListenableBuilder<List<AppNotification>>(
          valueListenable: controller,
          builder: (context, items, _) {
            final unread = controller.unreadCount;
            final today = items.where((n) => n.isToday).toList();
            final earlier = items.where((n) => !n.isToday).toList();
            return Column(
              children: [
                MessagesHeader(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    MediaQuery.paddingOf(context).top + 12,
                    12,
                    20,
                  ),
                  child: Row(
                    children: [
                      const HeaderBackButton(),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const WordReveal(
                              'Notifications',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              unread == 0
                                  ? 'You are all caught up'
                                  : '$unread unread',
                              style: const TextStyle(
                                color: Color(0xFFE2DAFF),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: unread == 0 ? null : controller.markAllRead,
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                          disabledForegroundColor: Colors.white.withValues(
                            alpha: 0.45,
                          ),
                        ),
                        child: const Text(
                          'Mark all read',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: items.isEmpty
                      ? const _EmptyNotifications()
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                          children: [
                            if (!controller.isLive)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Text(
                                  'Sample notifications. Live alerts start '
                                  'when Firebase sign-in is turned on.',
                                  key: const ValueKey(
                                    'notifications-demo-label',
                                  ),
                                  style: TextStyle(
                                    color: colors.mutedText,
                                    fontSize: 10,
                                  ),
                                ),
                              ),
                            if (today.isNotEmpty) ...[
                              const _SectionLabel('TODAY'),
                              for (final (i, n) in today.indexed)
                                FadeSlideIn(
                                  index: i,
                                  child: _NotificationTile(
                                    notification: n,
                                    onTap: () => _open(context, n),
                                  ),
                                ),
                            ],
                            if (earlier.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              const _SectionLabel('EARLIER'),
                              for (final (i, n) in earlier.indexed)
                                FadeSlideIn(
                                  index: today.length + i,
                                  child: _NotificationTile(
                                    notification: n,
                                    onTap: () => _open(context, n),
                                  ),
                                ),
                            ],
                          ],
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 10),
      child: Text(
        text,
        style: TextStyle(
          color: context.colors.mutedText,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.notification, required this.onTap});

  final AppNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final kind = notification.kind;
    final unread = !notification.read;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          key: ValueKey('notification-${notification.id}'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: unread
                    ? colors.primary.withValues(alpha: 0.35)
                    : Colors.transparent,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: kind.color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(kind.icon, color: kind.color, size: 21),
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
                              notification.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: colors.text,
                                fontSize: 13,
                                fontWeight: unread
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            notification.time,
                            style: TextStyle(
                              color: colors.mutedText,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              notification.body,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: colors.mutedText,
                                fontSize: 11,
                                height: 1.3,
                              ),
                            ),
                          ),
                          if (unread)
                            Container(
                              key: const ValueKey('unread-dot'),
                              margin: const EdgeInsets.only(left: 8, top: 3),
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: colors.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                    ],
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

class _EmptyNotifications extends StatelessWidget {
  const _EmptyNotifications();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(AppIcons.notificationsOff, color: colors.accentText, size: 32),
          const SizedBox(height: 12),
          Text(
            'No notifications yet',
            style: TextStyle(
              color: colors.text,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
