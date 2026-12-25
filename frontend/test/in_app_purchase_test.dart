import 'dart:async';

import 'package:clicksone_app/core/theme/app_themes.dart';
import 'package:clicksone_app/features/orders/data/orders_repository.dart';
import 'package:clicksone_app/features/orders/models/service_order.dart';
import 'package:clicksone_app/features/orders/screens/order_confirm_sheet.dart';
import 'package:clicksone_app/features/payments/payment_service.dart';
import 'package:clicksone_app/features/payments/product_ids.dart';
import 'package:clicksone_app/features/services/data/services_data.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// A store that can succeed, be cancelled or fail.
class _FakeStore implements PaymentService {
  _FakeStore({this.outcome = 'pay'});

  String outcome;
  final bought = <String>[];

  @override
  bool get enabled => true;

  @override
  Future<String?> priceFor(String productId) async => 'Rs 22,400';

  @override
  Future<PaymentReceipt> buy(String productId, {required String userId}) async {
    bought.add('$productId by $userId');
    return switch (outcome) {
      'cancel' => throw const PaymentCancelled(),
      'fail' => throw const PaymentFailed('The payment did not go through.'),
      _ => PaymentReceipt(
        productId: productId,
        transactionId: 'GPA.0001',
        store: 'play_store',
      ),
    };
  }
}

/// Saves orders in memory like Firestore would (not a demo repository).
class _Orders implements OrdersRepository {
  final placed = <OrderRequest>[];

  @override
  bool get isDemo => false;

  @override
  Future<ServiceOrder> place(OrderRequest request) async {
    placed.add(request);
    return ServiceOrder.fromRequest(
      'o${placed.length}',
      request,
      createdAt: DateTime.now(),
    );
  }

  @override
  Stream<List<ServiceOrder>> watchMine() => const Stream.empty();

  @override
  Stream<ServiceOrder?> watch(String id) => const Stream.empty();

  @override
  Future<void> cancel(String id) async {}

  @override
  Future<void> requestPayment(String id) async {}
}

final service = servicesData.firstWhere((s) => s.id == 'branding-identity');
final package = service.packages.firstWhere((p) => p.name == 'Business');

Future<void> openSheet(
  WidgetTester tester,
  _Orders orders,
  PaymentService payments,
) async {
  tester.view.physicalSize = const Size(1179, 2556);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppThemes.light,
      home: Scaffold(
        body: OrderConfirmSheet(
          service: service,
          package: package,
          repository: orders,
          payments: payments,
          payerId: 'uid-1',
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('Product IDs are store friendly and match service + package', () {
    expect(
      productIdFor('branding-identity', 'business'),
      'branding_identity_business',
    );
    expect(productIdFor('ui-ux-design', 'Basic'), 'ui_ux_design_basic');
    final ids = {
      for (final s in servicesData)
        for (final p in s.packages) productIdFor(s.id, p.id),
    };
    // Every package has its own product.
    expect(
      ids.length,
      servicesData.fold<int>(0, (sum, s) => sum + s.packages.length),
    );
    for (final id in ids) {
      expect(RegExp(r'^[a-z0-9_]+$').hasMatch(id), isTrue, reason: id);
    }
  });

  testWidgets('Paying places the order with the store receipt', (tester) async {
    final orders = _Orders();
    final store = _FakeStore();
    await openSheet(tester, orders, store);

    // The store's own price is shown.
    expect(find.text('Pay Rs 22,400'), findsOneWidget);
    await tester.tap(find.text('Pay Rs 22,400'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(store.bought, ['branding_identity_business by uid-1']);
    expect(orders.placed, hasLength(1));
    expect(orders.placed.single.payment?.transactionId, 'GPA.0001');
  });

  testWidgets('Closing the store sheet places no order and shows nothing', (
    tester,
  ) async {
    final orders = _Orders();
    await openSheet(tester, orders, _FakeStore(outcome: 'cancel'));
    await tester.tap(find.text('Pay Rs 22,400'));
    await tester.pumpAndSettle();
    expect(orders.placed, isEmpty);
    expect(find.text('Pay Rs 22,400'), findsOneWidget);
  });

  testWidgets('A failed payment places no order and says so', (tester) async {
    final orders = _Orders();
    await openSheet(tester, orders, _FakeStore(outcome: 'fail'));
    await tester.tap(find.text('Pay Rs 22,400'));
    await tester.pumpAndSettle();
    expect(orders.placed, isEmpty);
    expect(find.text('The payment did not go through.'), findsOneWidget);
  });

  testWidgets('Without a RevenueCat key orders are placed without payment', (
    tester,
  ) async {
    final orders = _Orders();
    await openSheet(tester, orders, const NoPayments());
    expect(find.textContaining('Place order'), findsOneWidget);
    expect(find.textContaining('No payment now'), findsOneWidget);
  });
}
