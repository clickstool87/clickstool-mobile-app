import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../../core/firebase/cloud_user.dart';
import '../../messages/data/firestore_messages_repository.dart';
import '../../messages/data/messages_repository.dart';
import '../../messages/models/app_notification.dart';
import '../models/service_order.dart';
import 'offer_orders.dart';

/// The customer's orders.
///
/// [FirestoreOrdersRepository] when the user is signed in to Firebase;
/// otherwise [DemoOrdersRepository], which keeps orders on this phone and
/// labels them as demo (see docs/FIREBASE_BACKEND.md, section 3).
abstract interface class OrdersRepository {
  /// Picks the backend for the current user.
  static OrdersRepository current() {
    final uid = cloudUserId();
    if (uid != null) {
      return FirestoreOrdersRepository(FirebaseFirestore.instance, uid);
    }
    return DemoOrdersRepository.instance;
  }

  /// True when orders are only kept on this phone.
  bool get isDemo;

  /// Newest first; updates when an order changes.
  Stream<List<ServiceOrder>> watchMine();

  Stream<ServiceOrder?> watch(String id);

  /// Saves the order (status Pending), opens its chat and adds an
  /// "Order placed" notification.
  Future<ServiceOrder> place(OrderRequest request);

  /// Only before work has started.
  Future<void> cancel(String id);

  /// Asks the team for payment details for an order awaiting payment.
  Future<void> requestPayment(String id);
}

class FirestoreOrdersRepository implements OrdersRepository {
  FirestoreOrdersRepository(this.db, this.uid);

  final FirebaseFirestore db;
  final String uid;

  CollectionReference<Map<String, dynamic>> get _orders =>
      db.collection('orders');

  @override
  bool get isDemo => false;

  @override
  Stream<List<ServiceOrder>> watchMine() => _orders
      .where('userId', isEqualTo: uid)
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map(
        (snapshot) => [
          for (final doc in snapshot.docs)
            ServiceOrder.fromMap(doc.id, doc.data()),
        ],
      );

  @override
  Stream<ServiceOrder?> watch(String id) => _orders
      .doc(id)
      .snapshots()
      .map(
        (doc) => doc.exists ? ServiceOrder.fromMap(doc.id, doc.data()!) : null,
      );

  @override
  Future<ServiceOrder> place(OrderRequest request) async {
    final orderRef = _orders.doc();
    // The rules check the price against services/{serviceId}.
    await orderRef.set({
      'userId': uid,
      'serviceId': request.serviceId,
      'serviceTitle': request.serviceTitle,
      'specialistName': request.specialistName,
      'packageId': request.packageId,
      'packageName': request.packageName,
      'packageDetails': request.packageDetails,
      'price': request.price,
      'currency': 'USD',
      'deliveryTime': request.deliveryTime,
      'requirements': request.requirements,
      'status': OrderStatus.pending.value,
      'conversationId': '',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      // Paid in the app: Apple/Google charged it and RevenueCat checked the
      // receipt before the purchase returned, so no server is needed.
      if (request.payment case final payment?) ...{
        'paymentStatus': 'paid',
        'paymentStore': payment.store,
        'paymentProductId': payment.productId,
        'paymentTransactionId': payment.transactionId,
      },
    });

    String? conversationId;
    try {
      conversationId = await FirestoreMessagesRepository(db, uid)
          .startOrderChat(
            orderId: orderRef.id,
            serviceId: request.serviceId,
            title: '${request.serviceTitle}: ${request.packageName}',
            firstMessage: orderMessage(request),
          );
      await orderRef.update({
        'conversationId': conversationId,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      await db.collection('users').doc(uid).collection('notifications').add({
        'type': 'order',
        'title': 'Order placed',
        'body':
            '${request.serviceTitle} (${request.packageName}) is waiting for the team.',
        'orderId': orderRef.id,
        'conversationId': conversationId,
        'read': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (error) {
      // The order is saved; the chat or notice can be retried later.
      debugPrint('Order extras failed: ${error.code}');
    }
    return ServiceOrder.fromRequest(
      orderRef.id,
      request,
      createdAt: DateTime.now(),
      conversationId: conversationId,
    );
  }

  @override
  Future<void> cancel(String id) => _orders.doc(id).update({
    'status': OrderStatus.cancelled.value,
    'updatedAt': FieldValue.serverTimestamp(),
  });

  @override
  Future<void> requestPayment(String id) =>
      OfferOrders(db, uid).requestPayment(id);
}

/// Orders kept in memory on this phone, for when Firebase sign-in is not on.
/// They disappear when the app restarts and are always labelled demo. The
/// order brief is still sent to the signed-in user's Clicks Team chat, so the
/// team sees it and it is saved with the chat.
class DemoOrdersRepository implements OrdersRepository {
  DemoOrdersRepository({
    NotificationsController? notifications,
    MessagesRepository? Function()? messages,
  }) : _notifications = notifications,
       _messages = messages ?? (() => MessagesRepository.current);

  static final instance = DemoOrdersRepository();

  final NotificationsController? _notifications;
  final MessagesRepository? Function() _messages;
  final _orders = <ServiceOrder>[];
  final _changes = StreamController<void>.broadcast();
  var _next = 1;

  @override
  bool get isDemo => true;

  /// Logout: forgets this phone's demo orders so the next account starts
  /// empty.
  void clear() {
    _orders.clear();
    _changes.add(null);
  }

  @override
  Stream<List<ServiceOrder>> watchMine() async* {
    yield List.unmodifiable(_orders);
    await for (final _ in _changes.stream) {
      yield List.unmodifiable(_orders);
    }
  }

  @override
  Stream<ServiceOrder?> watch(String id) async* {
    yield _find(id);
    await for (final _ in _changes.stream) {
      yield _find(id);
    }
  }

  ServiceOrder? _find(String id) {
    for (final order in _orders) {
      if (order.id == id) return order;
    }
    return null;
  }

  @override
  Future<ServiceOrder> place(OrderRequest request) async {
    final order = ServiceOrder.fromRequest(
      'demo-${(_next++).toString().padLeft(6, '0')}',
      request,
      createdAt: DateTime.now(),
      isDemo: true,
    );
    _orders.insert(0, order);
    _changes.add(null);
    await _sendBrief(request);
    (_notifications ?? appNotifications).add(
      AppNotification(
        id: 'order-${order.id}',
        kind: NotificationKind.progress,
        title: 'Order placed',
        body:
            '${request.serviceTitle} (${request.packageName}) is waiting for the team.',
        time: 'Just now',
        isToday: true,
        orderId: order.id,
      ),
    );
    return order;
  }

  /// Posts the order brief in the Clicks Team chat. The order is kept even
  /// if this fails (offline, signed out).
  Future<void> _sendBrief(OrderRequest request) async {
    final messages = _messages();
    if (messages == null) return;
    try {
      final chats = await messages.list();
      final id = chats.isEmpty ? null : chats.first.id;
      if (id != null) await messages.send(id, orderMessage(request));
    } on Exception catch (error) {
      debugPrint('Order brief not sent to chat: $error');
    }
  }

  @override
  Future<void> cancel(String id) async {
    final index = _orders.indexWhere((order) => order.id == id);
    if (index == -1 || !_orders[index].canCancel) return;
    _orders[index] = _orders[index].copyWith(status: OrderStatus.cancelled);
    _changes.add(null);
  }

  /// Custom offers need Firebase, so demo orders never wait for payment.
  @override
  Future<void> requestPayment(String id) async {}
}

/// The first chat message, so the team sees the brief right away.
String orderMessage(OrderRequest request) {
  final brief = request.requirements.trim();
  return 'New order: ${request.serviceTitle}, ${request.packageName} '
      'package (${request.packageDetails}) for \$${request.price}.'
      '${brief.isEmpty ? '' : '\n\nRequirements: $brief'}';
}
