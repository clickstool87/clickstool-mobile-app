import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:clicksone_app/app/session_gate.dart';
import 'package:clicksone_app/features/messages/models/app_notification.dart';
import 'package:clicksone_app/features/orders/data/orders_repository.dart';
import 'package:clicksone_app/features/orders/models/service_order.dart';
import 'package:clicksone_app/features/profile/screens/profile_screen.dart';

String _token(int exp) {
  String part(Map<String, Object> json) =>
      base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
  return '${part({'alg': 'HS256'})}.${part({'sub': '1', 'exp': exp})}.sig';
}

void main() {
  final now = DateTime.utc(2026, 12, 17, 10);
  final seconds = now.millisecondsSinceEpoch ~/ 1000;

  test('a saved sign-in past its expiry is expired', () {
    expect(tokenExpired(_token(seconds - 60), now: now), isTrue);
  });

  test('a saved sign-in before its expiry is kept', () {
    expect(tokenExpired(_token(seconds + 3600), now: now), isFalse);
  });

  test('an unreadable token is left for the API to judge', () {
    expect(tokenExpired('not-a-token', now: now), isFalse);
  });

  test('profile initials come from the signed-in name', () {
    expect(profileInitials('Zainab Test'), 'ZT');
    expect(profileInitials('ayesha'), 'A');
    expect(profileInitials('  '), '?');
  });

  test('logout forgets the last account\'s notifications and orders', () async {
    // What the previous account left in memory on this phone.
    appNotifications
      ..connect((_) {})
      ..replaceAll(const [
        AppNotification(
          id: 'private',
          kind: NotificationKind.progress,
          title: 'Order placed',
          body: 'Someone else\'s order',
          time: 'now',
          isToday: true,
        ),
      ]);
    await DemoOrdersRepository.instance.place(
      const OrderRequest(
        serviceId: 'branding-identity',
        serviceTitle: 'Branding & Brand Identity',
        specialistName: 'Icon',
        packageId: 'business',
        packageName: 'Business',
        packageDetails: 'Full brand kit',
        price: 180,
        deliveryTime: '5-7 days',
        requirements: '',
      ),
    );

    clearSignedInData();

    expect(appNotifications.isLive, isFalse);
    expect(appNotifications.value.any((n) => n.id == 'private'), isFalse);
    expect(await DemoOrdersRepository.instance.watchMine().first, isEmpty);
  });
}
