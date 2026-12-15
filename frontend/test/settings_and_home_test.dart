import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:clicksone_app/app/session_gate.dart';
import 'package:clicksone_app/core/api/api_client.dart';
import 'package:clicksone_app/core/session/session_store.dart';
import 'package:clicksone_app/core/theme/dark_mode.dart';
import 'package:clicksone_app/features/auth/screens/launch_screen.dart';
import 'package:clicksone_app/features/home/screens/home_screen.dart';
import 'package:clicksone_app/features/profile/screens/profile_screen.dart';
import 'package:clicksone_app/features/profile/screens/settings_screen.dart';

Widget themed(Widget home, {ThemeController? controller}) => ThemedApp(
  controller: controller ?? ThemeController(initialMode: ThemeMode.light),
  builder: (theme, darkTheme, mode) => MaterialApp(
    theme: theme,
    darkTheme: darkTheme,
    themeMode: mode,
    home: home,
  ),
);

ApiClient fakeApi() => ApiClient(
  baseUrl: 'http://test',
  client: MockClient((request) async {
    if (request.url.path == '/api/v1/profile/me') {
      return http.Response(
        jsonEncode({
          'id': 1,
          'name': 'Ayesha Khan',
          'email': 'demo@clicksone.dev',
          'location': 'Lahore, Pakistan',
          'services': [
            {
              'name': 'Logo & Brand Identity',
              'price': r'$250',
              'status': 'In Progress',
            },
            {'name': 'Web Design & Dev', 'price': r'$800', 'status': 'Active'},
            {'name': 'Video Editing', 'price': r'$300', 'status': 'Pending'},
          ],
        }),
        200,
      );
    }
    return http.Response('[]', 200);
  }),
);

void main() {
  testWidgets('Profile gear opens full Settings; Logout returns to sign-in', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final store = SessionStore(memoryOnly: true);
    await store.saveToken('signed-in-token');
    await tester.pumpWidget(
      themed(SessionGate(api: fakeApi(), sessionStore: store)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Clicks Studio'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('nav-profile')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.text('Change Password'), findsOneWidget);
    expect(find.text('Dark Mode'), findsOneWidget);
    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('Get Help'), findsOneWidget);
    expect(find.text('demo@clicksone.dev'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('settings-logout')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-logout')));
    await tester.pumpAndSettle();
    expect(find.text('Log out?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('confirm-logout')));
    await tester.pumpAndSettle();

    expect(find.byType(LaunchScreen), findsOneWidget);
    expect(find.byType(SettingsScreen), findsNothing);
    expect(find.byType(ProfileScreen), findsNothing);
    expect(await store.readToken(), isNull);
  });

  testWidgets('Cancelling Logout keeps the session', (tester) async {
    var signedOut = false;
    await tester.pumpWidget(
      themed(
        SettingsScreen(
          name: 'Ayesha Khan',
          email: 'demo@clicksone.dev',
          onSignOut: () async => signedOut = true,
        ),
      ),
    );
    await tester.ensureVisible(find.byKey(const ValueKey('settings-logout')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-logout')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(signedOut, isFalse);
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  testWidgets('Settings Dark Mode switches the theme', (tester) async {
    final controller = ThemeController(initialMode: ThemeMode.light);
    await tester.pumpWidget(
      themed(
        const SettingsScreen(name: 'Ayesha Khan', email: 'demo@clicksone.dev'),
        controller: controller,
      ),
    );
    await tester.tap(find.text('Dark Mode'));
    await tester.pumpAndSettle();
    expect(controller.mode, ThemeMode.dark);
  });

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('Home search filters services (${mode.name} mode)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360 * 3, 740 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        themed(
          HomeScreen(now: () => DateTime(2026, 12, 14, 15)),
          controller: ThemeController(initialMode: mode),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Good afternoon'), findsOneWidget);
      expect(find.text('Clicks Studio'), findsOneWidget);
      expect(find.byType(ProfileServiceRow), findsNWidgets(4));
      expect(find.textContaining('DEMO DATA'), findsOneWidget);

      await tester.enterText(find.byKey(const ValueKey('home-search')), 'web');
      await tester.pump();
      expect(find.byType(ProfileServiceRow), findsOneWidget);
      expect(find.text('Web Design & Dev'), findsOneWidget);
      expect(find.text('1 available'), findsOneWidget);

      await tester.enterText(find.byKey(const ValueKey('home-search')), 'zzz');
      await tester.pump();
      expect(find.text('No services match "zzz".'), findsOneWidget);

      await tester.tap(find.byTooltip('Clear search'));
      await tester.pump();
      expect(find.byType(ProfileServiceRow), findsNWidgets(4));
      expect(tester.takeException(), isNull);
    });
  }
}
