import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:clicksone_app/features/messages/data/firestore_messages_repository.dart';
import 'package:clicksone_app/features/messages/data/firestore_notifications.dart';
import 'package:clicksone_app/features/messages/data/messages_repository.dart';
import 'package:clicksone_app/features/messages/models/app_notification.dart';
import 'package:clicksone_app/features/messages/models/conversation.dart';
import 'package:clicksone_app/features/orders/data/orders_repository.dart';
import 'package:clicksone_app/features/orders/models/service_order.dart';
import 'package:clicksone_app/features/services/data/services_data.dart';
import 'package:clicksone_app/features/services/data/services_repository.dart';

const _request = OrderRequest(
  serviceId: 'branding-identity',
  serviceTitle: 'Branding & Brand Identity',
  specialistName: 'Icon',
  packageId: 'business',
  packageName: 'Business',
  packageDetails: 'Full brand kit + Guidelines',
  price: 180,
  deliveryTime: '5-7 days',
  requirements: 'Logo for a coffee shop',
);

void main() {
  group('Firestore orders', () {
    test('placing an order saves it, starts its chat and a notice', () async {
      final db = FakeFirebaseFirestore();
      final orders = FirestoreOrdersRepository(db, 'user-1');

      final order = await orders.place(_request);

      final saved = await db.collection('orders').doc(order.id).get();
      expect(saved['userId'], 'user-1');
      expect(saved['status'], 'pending');
      expect(saved['price'], 180);
      expect(saved['packageId'], 'business');
      expect(saved['conversationId'], order.conversationId);

      final chat = await db
          .collection('conversations')
          .doc(order.conversationId)
          .get();
      expect(chat['userId'], 'user-1');
      expect(chat['orderId'], order.id);
      final messages = await chat.reference.collection('messages').get();
      expect(messages.docs.single['senderRole'], 'customer');
      expect(messages.docs.single['text'], contains('Logo for a coffee shop'));

      final notices = await db
          .collection('users')
          .doc('user-1')
          .collection('notifications')
          .get();
      expect(notices.docs.single['title'], 'Order placed');
      expect(notices.docs.single['read'], isFalse);
    });

    test('only your own orders are listed, newest first', () async {
      final db = FakeFirebaseFirestore();
      final mine = FirestoreOrdersRepository(db, 'user-1');
      await mine.place(_request);
      await FirestoreOrdersRepository(db, 'user-2').place(_request);

      final list = await mine.watchMine().first;
      expect(list, hasLength(1));
      expect(list.single.serviceTitle, 'Branding & Brand Identity');
      expect(list.single.status, OrderStatus.pending);
    });

    test('a pending order can be cancelled', () async {
      final db = FakeFirebaseFirestore();
      final orders = FirestoreOrdersRepository(db, 'user-1');
      final order = await orders.place(_request);

      await orders.cancel(order.id);

      final updated = await orders.watch(order.id).first;
      expect(updated!.status, OrderStatus.cancelled);
      expect(updated.canCancel, isFalse);
    });
  });

  group('Firestore chat', () {
    test('lists the order chat and sends a message', () async {
      final db = FakeFirebaseFirestore();
      final order = await FirestoreOrdersRepository(
        db,
        'user-1',
      ).place(_request);
      final chats = FirestoreMessagesRepository(db, 'user-1');

      final list = await chats.list();
      expect(list.single.id, order.conversationId);
      expect(list.single.name, 'Branding & Brand Identity: Business');

      await chats.send(order.conversationId!, 'Can we add a mascot?');
      final detail = await chats.detail(order.conversationId!);
      expect(detail.messages.map((m) => m.body).last, 'Can we add a mascot?');
      expect(detail.messages.last.senderId, 'user-1');

      final chat = await db
          .collection('conversations')
          .doc(order.conversationId)
          .get();
      expect(chat['lastMessage'], 'Can we add a mascot?');
      expect(chat['unreadForTeam'], 2);
    });

    test('team replies show as the Clicks Team and are marked read', () async {
      final db = FakeFirebaseFirestore();
      final order = await FirestoreOrdersRepository(
        db,
        'user-1',
      ).place(_request);
      final ref = db.collection('conversations').doc(order.conversationId);
      await ref.collection('messages').add({
        'senderId': 'team-1',
        'senderRole': 'team',
        'text': 'Thanks! We are on it.',
        'createdAt': DateTime.now().add(const Duration(minutes: 1)),
      });
      await ref.update({'unreadForUser': 1});

      final detail = await FirestoreMessagesRepository(
        db,
        'user-1',
      ).detail(order.conversationId!);

      expect(detail.messages.last.senderName, 'Clicks Team');
      expect((await ref.get())['unreadForUser'], 0);
    });
  });

  group('Firestore notifications', () {
    test('show the user\'s notices and save read', () async {
      final db = FakeFirebaseFirestore();
      await FirestoreOrdersRepository(db, 'user-1').place(_request);
      final controller = NotificationsController();
      final sync = FirestoreNotifications(db, 'user-1')..listen(controller);
      await Future<void>.delayed(Duration.zero);

      expect(controller.isLive, isTrue);
      expect(controller.value.single.title, 'Order placed');
      expect(controller.value.single.orderId, isNotNull);

      controller.markRead(controller.value.single.id);
      await Future<void>.delayed(Duration.zero);
      final saved = await db
          .collection('users')
          .doc('user-1')
          .collection('notifications')
          .get();
      expect(saved.docs.single['read'], isTrue);
      sync.stop();
    });

    test('notice types get the right icon', () {
      expect(
        FirestoreNotifications.kindFor('message', 'New reply'),
        NotificationKind.message,
      );
      expect(
        FirestoreNotifications.kindFor('order', 'Files delivered'),
        NotificationKind.delivered,
      );
      expect(
        FirestoreNotifications.kindFor('order', 'Order in progress'),
        NotificationKind.progress,
      );
    });
  });

  group('Services catalog', () {
    test('Firestore texts and prices replace the app data', () async {
      final db = FakeFirebaseFirestore();
      await db.collection('services').doc('branding-identity').set({
        'title': 'Branding & Brand Identity',
        'specialistName': 'Icon',
        'description': 'From the website.',
        'packages': {
          'starter': {'name': 'Starter', 'details': 'Logo', 'price': 99},
          'business': {
            'name': 'Business',
            'details': 'Kit',
            'price': 199,
            'popular': true,
          },
        },
        'packageOrder': ['starter', 'business'],
      });

      final services = await ServicesRepository(db).load();

      expect(services, hasLength(servicesData.length));
      final branding = services.first;
      expect(branding.description, 'From the website.');
      expect(branding.packages.map((p) => p.price), [99, 199]);
      expect(branding.packages.last.id, 'business');
      expect(branding.popularIndex, 1);
      // Services without a document keep the app's data.
      expect(services[1].packages, servicesData[1].packages);
    });

    test('package ids come from their names', () {
      expect(servicesData.first.packages.first.id, 'starter');
      expect(
        servicesData
            .expand((s) => s.packages)
            .every((p) => RegExp(r'^[a-z0-9-]+$').hasMatch(p.id)),
        isTrue,
      );
    });
  });

  test('demo orders are labelled and add a notification', () async {
    final notices = NotificationsController(const []);
    final orders = DemoOrdersRepository(notifications: notices);

    final order = await orders.place(_request);

    expect(orders.isDemo, isTrue);
    expect(order.isDemo, isTrue);
    expect(notices.value.single.title, 'Order placed');
    expect(notices.value.single.orderId, order.id);
    expect((await orders.watchMine().first).single.id, order.id);
  });

  test('a demo order sends its brief to the Clicks Team chat', () async {
    final chat = _FakeChat();
    final orders = DemoOrdersRepository(
      notifications: NotificationsController(const []),
      messages: () => chat,
    );

    await orders.place(_request);

    expect(chat.sent.single.$1, '7');
    expect(chat.sent.single.$2, contains('Logo for a coffee shop'));
    expect(chat.sent.single.$2, contains('Business'));
  });
}

class _FakeChat implements MessagesRepository {
  final sent = <(String, String)>[];

  @override
  String? get userId => '1';

  @override
  Future<List<Conversation>> list({String search = ''}) async => const [
    Conversation(
      id: '7',
      name: 'Clicks Team',
      preview: '',
      timestamp: '',
      unreadCount: 0,
      avatarLabel: 'C',
      isDemo: false,
    ),
  ];

  @override
  Future<ConversationDetail> detail(String id) => throw UnimplementedError();

  @override
  Stream<void> get changes => const Stream.empty();

  @override
  Stream<void> conversationChanges(String id) => const Stream.empty();

  @override
  Future<Message> send(String id, String body) async {
    sent.add((id, body));
    return Message(
      id: 'm1',
      body: body,
      senderId: '1',
      createdAt: DateTime.now(),
    );
  }
}
