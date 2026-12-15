import 'package:flutter/material.dart';

import '../../../core/icons/app_icons.dart';
import '../data/messages_repository.dart';
import '../models/app_notification.dart';
import '../screens/notifications_screen.dart';

/// Bell with the unread badge that opens Notifications. Shares
/// [appNotifications] with the bell on Messages, so both badges agree.
class NotificationBell extends StatelessWidget {
  const NotificationBell({this.controller, this.messagesRepository, super.key});

  final NotificationsController? controller;
  final MessagesRepository? messagesRepository;

  @override
  Widget build(BuildContext context) {
    final notifications = controller ?? appNotifications;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          tooltip: 'Notifications',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => NotificationsScreen(
                controller: notifications,
                messagesRepository: messagesRepository,
              ),
            ),
          ),
          icon: const Icon(AppIcons.notifications, color: Colors.white),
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
                key: const ValueKey('notification-badge'),
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF5A6D),
                  borderRadius: BorderRadius.circular(10),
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
    );
  }
}
