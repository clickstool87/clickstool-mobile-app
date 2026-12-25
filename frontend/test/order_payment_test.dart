import 'package:clicksone_app/core/theme/app_themes.dart';
import 'package:clicksone_app/features/messages/data/firestore_messages_repository.dart';
import 'package:clicksone_app/features/orders/models/service_order.dart';
import 'package:clicksone_app/features/orders/screens/order_detail_screen.dart';
import 'package:clicksone_app/features/orders/screens/order_payment_screen.dart';
import 'package:clicksone_app/features/payments/order_payments.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// A card gateway that answers with the outcomes it is given.
class _Cards implements OrderPayments {
  _Cards(this.outcomes);

  final List<PaymentOutcome> outcomes;

  @override
  bool get takesCards => true;

  @override
  Future<PaymentOutcome> pay(ServiceOrder order) async => outcomes.removeAt(0);
}

Future<(FakeFirebaseFirestore, FirestoreMessagesRepository)> _accepted() async {
  final db = FakeFirebaseFirestore();
  await db.collection('offers').doc('o1').set({
    'userId': 'u1',
    'conversationId': 'c1',
    'serviceId': 'presentation-design',
    'serviceTitle': 'Presentation Design',
    'specialistName': 'Lyra',
    'price': 15,
    'deliveryDays': 2,
    'revisions': 1,
    'includes': ['Source file'],
    'status': 'pending',
    'createdAt': Timestamp.now(),
  });
  final chat = FirestoreMessagesRepository(db, 'u1');
  final offer = (await chat.offers().first).single;
  await chat.answerOffer(offer, accept: true);
  return (db, chat);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  test('Accepting an offer makes its order, awaiting payment', () async {
    final (_, chat) = await _accepted();
    final offer = (await chat.offers().first).single;
    await chat.ensureOfferOrder(offer);
    final order = (await chat.orders.watchMine().first).single;
    expect(order.id, 'o1');
    expect(order.status, OrderStatus.awaitingPayment);
    expect(order.price, 15);
    expect(order.packageDetails, '1 revision, Source file');
    expect(order.steps, OrderStatus.offerSteps);
    expect(order.canCancel, isTrue);
  });

  testWidgets('My order: ask for payment details, then paid by the team', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final (db, chat) = await _accepted();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppThemes.light,
        home: OrderDetailScreen(orderId: 'o1', repository: chat.orders),
      ),
    );
    await _settle(tester);
    expect(find.text('Awaiting payment'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('order-pay')));
    await _settle(tester);
    expect(find.byKey(const ValueKey('payment-by-team')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('payment-submit')));
    await _settle(tester);
    expect(find.byKey(const ValueKey('payment-requested')), findsOneWidget);
    expect(
      (await db.collection('orders').doc('o1').get())['paymentStatus'],
      'requested',
    );

    await db.collection('orders').doc('o1').update({
      'status': 'in_progress',
      'paymentStatus': 'paid',
      'paidAt': Timestamp.now(),
    });
    await _settle(tester);
    expect(find.byKey(const ValueKey('payment-confirmed')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('payment-done')));
    await _settle(tester);
    expect(find.byKey(const ValueKey('order-pay')), findsNothing);
  });

  testWidgets('With a card gateway: cancelled, failed, then processing', (
    tester,
  ) async {
    final (_, chat) = await _accepted();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppThemes.dark,
        home: OrderPaymentScreen(
          orderId: 'o1',
          repository: chat.orders,
          payments: _Cards([
            PaymentOutcome.cancelled,
            PaymentOutcome.failed,
            PaymentOutcome.processing,
          ]),
        ),
      ),
    );
    await _settle(tester);
    expect(find.text('Pay \$15'), findsOneWidget);
    for (final text in ['Payment cancelled', 'did not go through']) {
      await tester.tap(find.byKey(const ValueKey('payment-submit')));
      await _settle(tester);
      expect(find.textContaining(text), findsOneWidget);
    }
    await tester.tap(find.byKey(const ValueKey('payment-submit')));
    await _settle(tester);
    expect(find.byKey(const ValueKey('payment-processing')), findsOneWidget);
    expect(find.byKey(const ValueKey('payment-confirmed')), findsNothing);
  });
}
