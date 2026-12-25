import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../orders/models/service_order.dart' show dateFrom;
import '../models/conversation.dart';
import '../../orders/data/offer_orders.dart';
import '../../orders/data/orders_repository.dart';
import '../models/chat_offer.dart';
import 'chat_attachments.dart';
import 'chat_offers.dart';
import 'message_reactions.dart';
import 'messages_repository.dart';
import 'typing_status.dart';

/// Chats in Firestore: `conversations/{id}` with a `messages` subcollection.
/// Each order has its own chat; the Clicksone team replies from the console
/// (Spark plan, no server code). Structure: docs/FIREBASE_BACKEND.md.
class FirestoreMessagesRepository
    implements
        MessagesRepository,
        TypingStatus,
        AttachmentChat,
        ReactsToMessages,
        OfferChat {
  FirestoreMessagesRepository(this.db, this.uid)
    : _store = FirestoreAttachmentStore(db);

  final FirebaseFirestore db;
  final String uid;
  final FirestoreAttachmentStore _store;

  @override
  Future<Message> sendAttachment(
    String conversationId, {
    required String name,
    required String mime,
    required Uint8List bytes,
    required bool isImage,
  }) async {
    final (id, parts) = await _store.save(conversationId, uid, bytes);
    final attachment = MessageAttachment(
      id: id,
      name: name.length > 120 ? name.substring(name.length - 120) : name,
      mime: mime,
      size: bytes.length,
      parts: parts,
      isImage: isImage,
    );
    final text = attachment.fallbackText;
    final ref = _conversations.doc(conversationId);
    final added = await ref.collection('messages').add({
      'senderId': uid,
      'senderRole': 'customer',
      'text': text,
      'attachment': attachment.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    await ref.update({
      'lastMessage': isImage
          ? 'Sent a photo'
          : 'Sent a file: ${attachment.name}',
      'lastMessageAt': FieldValue.serverTimestamp(),
      'lastSenderRole': 'customer',
      'unreadForUser': 0,
      'unreadForTeam': FieldValue.increment(1),
    });
    return Message(
      id: added.id,
      body: text,
      senderId: uid,
      createdAt: DateTime.now(),
      senderName: 'You',
      attachment: attachment,
    );
  }

  @override
  Future<Uint8List> attachmentBytes(
    String conversationId,
    MessageAttachment attachment,
  ) => _store.load(conversationId, attachment);

  CollectionReference<Map<String, dynamic>> get _conversations =>
      db.collection('conversations');

  @override
  String? get userId => uid;

  @override
  Future<List<Conversation>> list({String search = ''}) async {
    final snapshot = await _conversations
        .where('userId', isEqualTo: uid)
        .orderBy('lastMessageAt', descending: true)
        .get();
    final query = search.trim().toLowerCase();
    return [
      for (final doc in snapshot.docs)
        if (query.isEmpty ||
            '${doc.data()['title']} ${doc.data()['lastMessage']}'
                .toLowerCase()
                .contains(query))
          _conversation(doc.id, doc.data()),
    ];
  }

  @override
  Future<ConversationDetail> detail(String id) async {
    final ref = _conversations.doc(id);
    final conversation = await ref.get();
    final messages = await ref
        .collection('messages')
        .orderBy('createdAt')
        .get();
    // Opening the chat reads everything the team sent.
    if ((conversation.data()?['unreadForUser'] as num? ?? 0) > 0) {
      await ref.update({'unreadForUser': 0});
    }
    return ConversationDetail(
      id: id,
      name: conversation.data()?['title'] as String? ?? 'Clicks Team',
      messages: [for (final doc in messages.docs) _message(doc.id, doc.data())],
    );
  }

  @override
  Future<Message> send(String id, String body) async {
    final text = body.trim();
    final ref = _conversations.doc(id);
    final added = await ref.collection('messages').add({
      'senderId': uid,
      'senderRole': 'customer',
      'text': text,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await ref.update({
      'lastMessage': text,
      'lastMessageAt': FieldValue.serverTimestamp(),
      'lastSenderRole': 'customer',
      'unreadForUser': 0,
      'unreadForTeam': FieldValue.increment(1),
    });
    return Message(
      id: added.id,
      body: text,
      senderId: uid,
      createdAt: DateTime.now(),
      senderName: 'You',
    );
  }

  @override
  Future<void> react(String conversationId, String messageId, String? emoji) =>
      _conversations
          .doc(conversationId)
          .collection('messages')
          .doc(messageId)
          .update({'reactions.$uid': emoji ?? FieldValue.delete()});

  @override
  Stream<List<ChatOffer>> offers() => db
      .collection('offers')
      .where('userId', isEqualTo: uid)
      .snapshots()
      .map(
        (snapshot) => [
          for (final doc in snapshot.docs)
            ChatOffer.fromMap(doc.id, doc.data()),
        ],
      );

  @override
  Future<void> answerOffer(ChatOffer offer, {required bool accept}) =>
      OfferOrders(db, uid).answer(offer, accept: accept);

  @override
  Future<void> ensureOfferOrder(ChatOffer offer) =>
      OfferOrders(db, uid).ensure(offer);

  @override
  OrdersRepository get orders => FirestoreOrdersRepository(db, uid);

  @override
  Stream<void> get changes =>
      _conversations.where('userId', isEqualTo: uid).snapshots().map((_) {});

  @override
  Stream<DateTime?> teamTypingAt(String conversationId) =>
      _conversations.doc(conversationId).snapshots().map((doc) {
        final value = doc.data()?['teamTypingAt'];
        return value == null ? null : dateFrom(value);
      });

  @override
  Future<void> markTyping(String conversationId) async {
    try {
      await _conversations.doc(conversationId).update({
        'customerTypingAt': FieldValue.serverTimestamp(),
      });
    } on Exception {
      // Rules not deployed yet, offline, ...: typing is only a nicety.
    }
  }

  @override
  Stream<void> conversationChanges(String id) =>
      _conversations.doc(id).collection('messages').snapshots().map((_) {});

  /// Starts the chat for a new order, with the customer's first message.
  /// Returns the conversation id.
  Future<String> startOrderChat({
    required String orderId,
    required String serviceId,
    required String title,
    required String firstMessage,
  }) async {
    final ref = _conversations.doc();
    await ref.set({
      'userId': uid,
      'title': title,
      'serviceId': serviceId,
      'orderId': orderId,
      'lastMessage': firstMessage,
      'lastMessageAt': FieldValue.serverTimestamp(),
      'lastSenderRole': 'customer',
      'unreadForUser': 0,
      'unreadForTeam': 1,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await ref.collection('messages').add({
      'senderId': uid,
      'senderRole': 'customer',
      'text': firstMessage,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  static Conversation _conversation(String id, Map<String, dynamic> data) {
    final title = data['title'] as String? ?? 'Clicks Team';
    final at = dateFrom(data['lastMessageAt']);
    return Conversation(
      id: id,
      name: title,
      preview: data['lastMessage'] as String? ?? '',
      timestamp: at == null ? '' : displayTime(at),
      unreadCount: (data['unreadForUser'] as num?)?.toInt() ?? 0,
      avatarLabel: 'C',
      isDemo: false,
      kind: 'team',
    );
  }

  Message _message(String id, Map<String, dynamic> data) {
    final fromTeam = data['senderRole'] == 'team';
    return Message(
      id: id,
      body: data['text'] as String? ?? '',
      senderId: data['senderId'] as String? ?? '',
      createdAt: dateFrom(data['createdAt']) ?? DateTime.now(),
      senderName: fromTeam ? 'Clicks Team' : 'You',
      attachment: MessageAttachment.fromMap(data['attachment']),
      reactions: reactionsFrom(data['reactions']),
      offerId: data['offerId'] as String?,
    );
  }
}
