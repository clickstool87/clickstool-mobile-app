import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'csr_models.dart';

/// Everything the CSR dashboard reads and changes. The live version works on
/// the same Firestore data as the app, so a change here shows in the
/// client's app at once.
abstract class CsrRepository {
  /// True for the labelled demo data.
  bool get isDemo;

  Stream<List<CsrOrder>> orders();
  Stream<List<CsrConversation>> conversations();
  Stream<List<CsrMessage>> messages(String conversationId);
  Stream<Map<String, CsrClient>> clients();

  /// Moves an order along and tells the client in their app.
  Future<void> setStatus(CsrOrder order, OrderStatus status);

  /// Replies in a chat as "Clicks Team" and tells the client.
  Future<void> reply(CsrConversation conversation, String text);

  /// The team has read the chat.
  Future<void> markRead(String conversationId);

  /// Shows "Typing..." in the client's app for a few seconds.
  Future<void> typing(String conversationId);
}

class FirestoreCsrRepository implements CsrRepository {
  FirestoreCsrRepository(this.db, this.member);

  final FirebaseFirestore db;
  final CsrMember member;

  final _lastTyping = <String, DateTime>{};

  @override
  bool get isDemo => false;

  @override
  Stream<List<CsrOrder>> orders() => db
      .collection('orders')
      .orderBy('createdAt', descending: true)
      .limit(300)
      .snapshots()
      .map(
        (snapshot) => [
          for (final doc in snapshot.docs)
            CsrOrder(
              order: ServiceOrder.fromMap(doc.id, doc.data()),
              userId: doc.data()['userId'] as String? ?? '',
            ),
        ],
      );

  @override
  Stream<List<CsrConversation>> conversations() => db
      .collection('conversations')
      .orderBy('lastMessageAt', descending: true)
      .limit(300)
      .snapshots()
      .map(
        (snapshot) => [
          for (final doc in snapshot.docs)
            CsrConversation.fromMap(doc.id, doc.data()),
        ],
      );

  @override
  Stream<List<CsrMessage>> messages(String conversationId) => db
      .collection('conversations')
      .doc(conversationId)
      .collection('messages')
      .orderBy('createdAt')
      .snapshots()
      .map(
        (snapshot) => [
          for (final doc in snapshot.docs)
            CsrMessage.fromMap(doc.id, doc.data()),
        ],
      );

  @override
  Stream<Map<String, CsrClient>> clients() => db
      .collection('users')
      .limit(1000)
      .snapshots()
      .map(
        (snapshot) => {
          for (final doc in snapshot.docs)
            doc.id: CsrClient(
              uid: doc.id,
              name: doc.data()['name'] as String? ?? 'Client',
              email: doc.data()['email'] as String? ?? '',
            ),
        },
      );

  @override
  Future<void> setStatus(CsrOrder order, OrderStatus status) async {
    final batch = db.batch()
      ..update(db.collection('orders').doc(order.id), {
        'status': status.value,
        'updatedAt': FieldValue.serverTimestamp(),
      })
      ..set(
        db
            .collection('users')
            .doc(order.userId)
            .collection('notifications')
            .doc(),
        {
          'type': 'order',
          'title': 'Order ${status.label.toLowerCase()}',
          'body':
              'Your ${order.order.serviceTitle} order ${order.order.number} '
              'is now ${status.label}.',
          'orderId': order.id,
          'conversationId': order.order.conversationId ?? '',
          'read': false,
          'createdAt': FieldValue.serverTimestamp(),
        },
      );
    await batch.commit();
  }

  @override
  Future<void> reply(CsrConversation conversation, String text) async {
    final body = text.trim();
    if (body.isEmpty) return;
    final ref = db.collection('conversations').doc(conversation.id);
    final batch = db.batch()
      ..set(ref.collection('messages').doc(), {
        'senderId': member.uid,
        'senderRole': 'team',
        'text': body,
        'createdAt': FieldValue.serverTimestamp(),
      })
      ..update(ref, {
        'lastMessage': body,
        'lastMessageAt': FieldValue.serverTimestamp(),
        'lastSenderRole': 'team',
        'unreadForTeam': 0,
        'unreadForUser': FieldValue.increment(1),
        'teamTypingAt': null,
      })
      ..set(
        db
            .collection('users')
            .doc(conversation.userId)
            .collection('notifications')
            .doc(),
        {
          'type': 'message',
          'title': 'New reply from Clicks Team',
          'body': body.length > 140 ? '${body.substring(0, 140)}…' : body,
          'orderId': conversation.orderId,
          'conversationId': conversation.id,
          'read': false,
          'createdAt': FieldValue.serverTimestamp(),
        },
      );
    await batch.commit();
  }

  @override
  Future<void> markRead(String conversationId) => db
      .collection('conversations')
      .doc(conversationId)
      .update({'unreadForTeam': 0});

  @override
  Future<void> typing(String conversationId) async {
    // At most every 3 seconds; the app shows "Typing..." for 6.
    final last = _lastTyping[conversationId];
    if (last != null && DateTime.now().difference(last).inSeconds < 3) return;
    _lastTyping[conversationId] = DateTime.now();
    try {
      await db.collection('conversations').doc(conversationId).update({
        'teamTypingAt': FieldValue.serverTimestamp(),
      });
    } on Exception {
      // Typing is only a nicety.
    }
  }
}
