import 'dart:convert';

import 'package:clicksone_app/core/api/api_client.dart';
import 'package:clicksone_app/core/theme/app_themes.dart';
import 'package:clicksone_app/features/messages/data/messages_repository.dart';
import 'package:clicksone_app/features/messages/screens/messages_inbox_screen.dart';
import 'package:clicksone_app/features/orders/data/orders_repository.dart';
import 'package:clicksone_app/features/profile/data/profile_repository.dart';
import 'package:clicksone_app/features/profile/screens/profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// A signed-in user must only ever see their own data: no sample name,
/// sample services or sample chats.
ApiClient api({bool profileFails = false}) => ApiClient(
  baseUrl: 'http://test',
  client: MockClient((request) async {
    if (request.url.path == '/api/v1/profile/me') {
      if (profileFails) return http.Response('{"detail":"down"}', 500);
      return http.Response(
        jsonEncode({
          'id': 7,
          'name': 'Zainab Abbas',
          'email': 'zainab@example.com',
          'location': '',
          'services': [],
        }),
        200,
      );
    }
    return http.Response('[]', 200); // no chats yet
  }),
);

Future<void> show(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(1179, 2556);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(theme: AppThemes.light, home: screen));
  await tester.pumpAndSettle();
}

void main() {
  final orders = DemoOrdersRepository(messages: () => null);

  testWidgets('Profile shows the signed-in name, never sample data', (
    tester,
  ) async {
    await show(
      tester,
      ProfileScreen(
        repository: ProfileRepository(api(), 'token'),
        ordersRepository: orders,
      ),
    );
    expect(find.text('Zainab Abbas'), findsOneWidget);
    expect(find.text('zainab@example.com'), findsOneWidget);
    expect(find.textContaining('Ayesha'), findsNothing);
    expect(find.text('DEMO DATA'), findsNothing);
    expect(find.text('DEMO PROFILE'), findsNothing);
    expect(find.byType(ProfileServiceRow), findsNothing);
    expect(find.text('No active services yet'), findsOneWidget);
  });

  testWidgets('A profile error shows Try again, not a sample name', (
    tester,
  ) async {
    await show(
      tester,
      ProfileScreen(
        repository: ProfileRepository(api(profileFails: true), 'token'),
        ordersRepository: orders,
      ),
    );
    expect(find.textContaining('Ayesha'), findsNothing);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('Messages shows no sample chat when the user has none', (
    tester,
  ) async {
    await show(
      tester,
      MessagesInboxScreen(repository: ApiMessagesRepository(api(), 'token')),
    );
    expect(find.text('Clicks Team'), findsNothing);
    expect(find.textContaining('logo'), findsNothing);
  });
}
