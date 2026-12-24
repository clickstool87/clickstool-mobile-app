import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../../core/firebase/cloud_user.dart';
import '../../orders/models/service_order.dart' show dateFrom;
import '../models/app_notification.dart';
import '../models/conversation.dart' show displayTime;

/// Keeps [NotificationsController] in step with
/// `users/{uid}/notifications` in Firestore. Does nothing when the user is
/// not signed in to Firebase, so the sample notifications stay.
class FirestoreNotifications {
  FirestoreNotifications(this.db, this.uid);

  final FirebaseFirestore db;
  final String uid;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _subscription;

  static FirestoreNotifications? _current;

  /// Starts syncing [controller] for the signed-in Firebase user.
  static void start(NotificationsController controller) {
    final uid = cloudUserId();
    if (uid == null) return;
    if (_current?.uid == uid) return;
    _current?.stop();
    _current = FirestoreNotifications(FirebaseFirestore.instance, uid)
      ..listen(controller);
    // Lets the team see the client's name and country in the CSR dashboard.
    saveClientProfile(FirebaseFirestore.instance);
  }

  /// Logout: stops the signed-in user's listener and puts the labelled
  /// sample notifications back, so the next account never sees this one's.
  static void reset(NotificationsController controller) {
    _current?.stop();
    _current = null;
    controller.disconnect();
  }

  CollectionReference<Map<String, dynamic>> get _collection =>
      db.collection('users').doc(uid).collection('notifications');

  void listen(NotificationsController controller) {
    controller
      ..connect(markRead)
      ..replaceAll(const []);
    _subscription = _collection
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots()
        .listen(
          (snapshot) => controller.replaceAll([
            for (final doc in snapshot.docs) fromMap(doc.id, doc.data()),
          ]),
          onError: (Object error) =>
              debugPrint('Notifications unavailable: $error'),
        );
  }

  Future<void> markRead(String id) async {
    try {
      await _collection.doc(id).update({'read': true});
    } on FirebaseException catch (error) {
      debugPrint('Could not mark notification read: ${error.code}');
    }
  }

  void stop() => _subscription?.cancel();

  static AppNotification fromMap(String id, Map<String, dynamic> data) {
    final title = data['title'] as String? ?? '';
    final created = dateFrom(data['createdAt']) ?? DateTime.now();
    final now = DateTime.now();
    final isToday =
        created.year == now.year &&
        created.month == now.month &&
        created.day == now.day;
    return AppNotification(
      id: id,
      kind: kindFor(data['type'] as String?, title),
      title: title,
      body: data['body'] as String? ?? '',
      time: isToday ? displayTime(created) : formatOrderDay(created, now),
      isToday: isToday,
      read: data['read'] as bool? ?? false,
      orderId: data['orderId'] as String?,
      conversationId: data['conversationId'] as String?,
    );
  }

  static NotificationKind kindFor(String? type, String title) {
    final text = title.toLowerCase();
    if (type == 'message') return NotificationKind.message;
    if (type == 'system') return NotificationKind.news;
    if (text.contains('deliver') || text.contains('complete')) {
      return NotificationKind.delivered;
    }
    if (text.contains('review') || text.contains('rate')) {
      return NotificationKind.review;
    }
    return NotificationKind.progress;
  }

  static String formatOrderDay(DateTime date, DateTime now) {
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    if (date.year == yesterday.year &&
        date.month == yesterday.month &&
        date.day == yesterday.day) {
      return 'Yesterday';
    }
    final days = DateTime(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime(date.year, date.month, date.day)).inDays;
    return '$days days ago';
  }
}
