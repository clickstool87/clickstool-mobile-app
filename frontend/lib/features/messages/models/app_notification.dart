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
    this.orderId,
    this.conversationId,
  });

  final String id;
  final NotificationKind kind;
  final String title;
  final String body;
  final String time;
  final bool isToday;
  final bool read;

  /// Opens this order when tapped.
  final String? orderId;
  final String? conversationId;

  AppNotification markedRead() => AppNotification(
    id: id,
    kind: kind,
    title: title,
    body: body,
    time: time,
    isToday: isToday,
    read: true,
    orderId: orderId,
    conversationId: conversationId,
  );
}

/// Holds the notifications list; the bell's badge and the Notifications
/// screen both listen to it, so reading one updates the other.
///
/// Sample data until Firestore notifications are connected; then
/// [connect] replaces them with the user's own.
class NotificationsController extends ValueNotifier<List<AppNotification>> {
  NotificationsController([List<AppNotification>? items])
    : super(items ?? demoNotifications);

  /// Saves "read" to the backend (Firestore); null for sample data.
  ValueChanged<String>? _onRead;

  /// True once the list comes from the backend instead of sample data.
  bool get isLive => _onRead != null;

  int get unreadCount => value.where((n) => !n.read).length;

  /// Shows the backend's notifications from now on.
  void connect(ValueChanged<String> onRead) => _onRead = onRead;

  void replaceAll(List<AppNotification> items) => value = items;

  /// Back to the labelled sample data, e.g. after logout.
  void disconnect() {
    _onRead = null;
    value = demoNotifications;
  }

  /// Adds one at the top (used for orders kept on this phone).
  void add(AppNotification notification) =>
      value = [notification, ...value.where((n) => n.id != notification.id)];

  void markRead(String id) {
    final wasUnread = value.any((n) => n.id == id && !n.read);
    value = [for (final n in value) n.id == id ? n.markedRead() : n];
    if (wasUnread) _onRead?.call(id);
  }

  void markAllRead() {
    final unread = [
      for (final n in value)
        if (!n.read) n.id,
    ];
    value = [for (final n in value) n.markedRead()];
    for (final id in unread) {
      _onRead?.call(id);
    }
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
