import 'package:clicksone_app/core/theme/app_themes.dart';
import 'package:clicksone_app/features/messages/models/app_notification.dart';
import 'package:clicksone_app/features/orders/data/orders_repository.dart';
import 'package:clicksone_app/features/orders/models/service_order.dart';
import 'package:clicksone_app/features/orders/screens/order_detail_screen.dart';
import 'package:clicksone_app/features/profile/screens/profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

OrderRequest request(String title) => OrderRequest(
  serviceId: title.toLowerCase(),
  serviceTitle: title,
  specialistName: 'Icon',
  packageId: 'standard',
  packageName: 'Standard',
  packageDetails: 'Details',
  price: 250,
  deliveryTime: '3 days',
  requirements: 'None',
);

void main() {
  testWidgets('Active Services shows open orders, not cancelled ones', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final orders = DemoOrdersRepository(
      notifications: NotificationsController(),
      messages: () => null,
    );
    final logo = await orders.place(request('Logo & Brand Identity'));
    final web = await orders.place(request('Web Design & Dev'));
    await orders.cancel(web.id);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppThemes.light,
        home: ProfileScreen(ordersRepository: orders),
      ),
    );
    await tester.pump();

    expect(find.byKey(ValueKey('profile-order-${logo.id}')), findsOneWidget);
    expect(find.byKey(ValueKey('profile-order-${web.id}')), findsNothing);
    expect(find.text('Standard · \$250'), findsOneWidget);
    expect(find.text('Pending'), findsOneWidget);
    expect(find.text('My Orders'), findsNothing);
    expect(find.text('DEMO DATA'), findsOneWidget);

    // A row opens that order.
    await tester.tap(find.byKey(ValueKey('profile-order-${logo.id}')));
    await tester.pumpAndSettle();
    expect(find.byType(OrderDetailScreen), findsOneWidget);
  });
}
