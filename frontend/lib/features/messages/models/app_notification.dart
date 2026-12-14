import 'package:flutter/material.dart';

import '../../../core/icons/app_icons.dart';

/// What a notification is about. Each kind has its own icon and colour.
enum NotificationKind {
  message(AppIcons.chat, Color(0xFF6732FF)),
  progress(AppIcons.pending, Color(0xFFFFA62B)),
  delivered(AppIcons.verified, Color(0xFF37B980)),
  review(AppIcons.star, Color(0xFFFFC233)),
  news(AppIcons.sparkle, Color(0xFFFF5A6D));

  const NotificationKind(this.icon, this.color);

  final IconData icon;
  final Color color;
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.time,
    required this.isToday,
    this.read = false,
  });

  final String id;
  final NotificationKind kind;
  final String title;
  final String body;
  final String time;
  final bool isToday;
  final bool read;

  AppNotification markedRead() => AppNotification(
    id: id,
    kind: kind,
    title: title,
    body: body,
    time: time,
    isToday: isToday,
    read: true,
  );
}

/// Holds the notifications list; the bell's badge and the Notifications
/// screen both listen to it, so reading one updates the other.
///
/// Sample data until the backend has a notifications endpoint.
class NotificationsController extends ValueNotifier<List<AppNotification>> {
  NotificationsController([List<AppNotification>? items])
    : super(items ?? demoNotifications);

  int get unreadCount => value.where((n) => !n.read).length;

  void markRead(String id) {
    value = [for (final n in value) n.id == id ? n.markedRead() : n];
  }

  void markAllRead() {
    value = [for (final n in value) n.markedRead()];
  }
}

/// The app-wide notifications, shared by every Messages screen.
final appNotifications = NotificationsController();

const demoNotifications = [
  AppNotification(
    id: 'message-1',
    kind: NotificationKind.message,
    title: 'New message from Clicks Team',
    body: 'Your latest project update is ready to review.',
    time: '10:42 AM',
    isToday: true,
  ),
  AppNotification(
    id: 'progress-1',
    kind: NotificationKind.progress,
    title: 'Order in progress',
    body: 'Logo & Brand Identity is now in progress.',
    time: '9:15 AM',
    isToday: true,
  ),
  AppNotification(
    id: 'delivered-1',
    kind: NotificationKind.delivered,
    title: 'Files delivered',
    body: 'The first concepts for Web Design & Dev are ready.',
    time: 'Yesterday',
    isToday: false,
  ),
  AppNotification(
    id: 'review-1',
    kind: NotificationKind.review,
    title: 'Rate your experience',
    body: 'How was your Social Media Design order?',
    time: 'Yesterday',
    isToday: false,
    read: true,
  ),
  AppNotification(
    id: 'news-1',
    kind: NotificationKind.news,
    title: 'New service available',
    body: 'Fashion & Apparel Design is now open for orders.',
    time: '2 days ago',
    isToday: false,
    read: true,
  ),
];
