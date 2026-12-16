import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:clicksone_app/features/messages/models/app_notification.dart';
import 'package:clicksone_app/features/orders/data/orders_repository.dart';

import 'package:clicksone_app/app/app_shell.dart';
import 'package:clicksone_app/features/services/data/services_data.dart';
import 'package:clicksone_app/features/services/screens/service_detail_screen.dart';
import 'package:clicksone_app/features/services/screens/services_screen.dart';

void main() {
  test('14 characters in website order, each with a service', () {
    expect(servicesData.length, 14);
    expect(servicesData.map((s) => s.characterName).toList(), [
      'Icon', 'Nexa', 'Aksel', 'Lyra', 'Victor', 'Ziva', 'Jinpark', //
      'Nero', 'Blaze', 'Knox', 'Nova', 'Zora', 'Jacks', 'Goldie',
    ]);
  });

  test('services with packages have three and one popular', () {
    for (final service in servicesData.where((s) => s.hasPackages)) {
      expect(service.packages.length, 3, reason: service.title);
      expect(
        service.packages.where((p) => p.isPopular).length,
        1,
        reason: service.title,
      );
    }
    expect(servicesData.where((s) => !s.hasPackages).map((s) => s.title), [
      'Fashion & Apparel',
    ]);
  });

  testWidgets('View Packages opens the centred character\'s service', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(home: MainShell(initialIndex: 1)),
    );
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('What We Do'), findsOneWidget);
    expect(find.text('Icon'), findsWidgets);

    await tester.tap(find.text('View Packages'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.text('Choose a Package'), findsOneWidget);
    expect(find.text('\$180'), findsOneWidget);
  });

  testWidgets('characters move to the next one on their own', (tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(home: MainShell(initialIndex: 1)),
    );
    await tester.pump(ServicesScreen.autoMoveInterval);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    await tester.tap(find.text('View Packages'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    // Nexa (UI/UX Design) is now in the centre.
    expect(find.text('\$280'), findsOneWidget);
  });

  testWidgets('Order Now places a demo order and opens it', (tester) async {
    final orders = DemoOrdersRepository(
      notifications: NotificationsController(const []),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: ServiceDetailScreen(
          service: servicesData.first,
          ordersRepository: orders,
        ),
      ),
    );

    await tester.ensureVisible(find.text('Starter'));
    await tester.tap(find.text('Starter'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Order Now'));
    await tester.tap(find.text('Order Now'));
    await tester.pumpAndSettle();

    expect(find.text('Confirm your order'), findsOneWidget);
    expect(find.byKey(const ValueKey('order-demo-note')), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('order-requirements')),
      'Logo for a coffee shop',
    );
    await tester.ensureVisible(find.byKey(const ValueKey('place-order')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('place-order')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Order #'), findsOneWidget);
    expect(find.text('\$80'), findsOneWidget);
    expect(find.text('Pending'), findsWidgets);
    final saved = await orders.watchMine().first;
    expect(saved.single.packageId, 'starter');
    expect(saved.single.requirements, 'Logo for a coffee shop');
  });

  testWidgets('Fashion & Apparel shows packages coming soon', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: ServiceDetailScreen(service: servicesData.last)),
    );

    expect(find.text('Packages coming soon'), findsOneWidget);
    expect(find.text('Order Now'), findsNothing);
    expect(find.text('Meet Goldie'), findsOneWidget);
  });
}
