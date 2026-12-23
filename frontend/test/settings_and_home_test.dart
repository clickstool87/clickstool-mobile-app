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
import 'package:clicksone_app/features/home/services/assistant_service.dart';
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
  test('specialist video mapping keeps stable IDs and artwork fallbacks', () {
    expect(
      videoAssetFor(homeSpecialists.firstWhere((item) => item.name == 'Nova')),
      'assets/character_videos/nova_center_popup.mp4',
    );
    expect(
      videoAssetFor(homeSpecialists.firstWhere((item) => item.name == 'Icon')),
      isNull,
    );
    expect(
      videoAssetFor(homeSpecialists.firstWhere((item) => item.name == 'Knox')),
      isNull,
    );
  });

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
    expect(find.byKey(const ValueKey('home-wordmark')), findsOneWidget);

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

  for (final (mode, size) in [
    (ThemeMode.light, const Size(390, 844)),
    (ThemeMode.dark, const Size(320, 640)),
  ]) {
    testWidgets(
      'Home shows portraits and opens offline Ask Apex (${mode.name})',
      (tester) async {
        tester.view.physicalSize = size * 3;
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          themed(
            HomeScreen(now: () => DateTime(2026, 12, 14, 15)),
            controller: ThemeController(initialMode: mode),
          ),
        );
        await tester.pumpAndSettle();

        final island = find.byKey(const ValueKey('home-island'));
        final search = find.byKey(const ValueKey('home-search'));
        expect(find.text('Good afternoon'), findsOneWidget);
        expect(find.byKey(const ValueKey('home-wordmark')), findsOneWidget);
        expect(
          tester.getTopLeft(search).dy,
          greaterThan(tester.getBottomLeft(island).dy),
        );
        expect(find.byType(ProfileServiceRow), findsNothing);
        expect(find.textContaining('DEMO DATA'), findsNothing);

        const names = [
          'Icon',
          'Nexa',
          'Aksel',
          'Lyra',
          'Victor',
          'Ziva',
          'Jinpark',
          'Nero',
          'Blaze',
          'Knox',
          'Nova',
          'Zora',
          'Jacks',
          'Goldie',
        ];
        // Rows tilt into place as they scroll into view; scroll to the end
        // so every row has settled before measuring.
        await tester.drag(find.byType(ListView).first, const Offset(0, -800));
        await tester.pumpAndSettle();
        final centers = <Offset>[];
        for (final name in names) {
          final portrait = find.byKey(ValueKey('home-specialist-$name'));
          expect(portrait, findsOneWidget);
          expect(find.bySemanticsLabel(RegExp('^$name')), findsOneWidget);
          expect(find.text(name), findsOneWidget);
          centers.add(tester.getCenter(portrait));
        }
        expect(centers.take(5).map((point) => point.dy).toSet(), hasLength(1));
        expect(
          centers.skip(5).take(5).map((point) => point.dy).toSet(),
          hasLength(1),
        );
        expect(centers.skip(10).map((point) => point.dy).toSet(), hasLength(1));
        expect(centers[5].dy, greaterThan(centers[0].dy));
        expect(centers[10].dy, greaterThan(centers[5].dy));
        for (var column = 0; column < 5; column++) {
          expect(centers[column + 5].dx, centers[column].dx);
          if (column > 0) {
            expect(centers[column].dx, greaterThan(centers[column - 1].dx));
          }
        }

        await tester.ensureVisible(search);
        await tester.tap(search);
        await tester.pumpAndSettle();
        expect(find.text('Ask Apex'), findsOneWidget);
        final preset = find.text('I need a logo');
        await tester.ensureVisible(preset);
        await tester.tap(preset);
        await tester.pump();
        expect(find.text('Apex is thinking…'), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 1500));
        await tester.pumpAndSettle();
        expect(find.text('Icon · Branding'), findsOneWidget);

        await tester.enterText(find.byType(TextField), 'Newsletter design');
        await tester.tap(find.widgetWithText(FilledButton, 'Ask'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1500));
        await tester.pumpAndSettle();
        expect(find.text('Jacks · Email'), findsOneWidget);

        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();
        expect(find.text('Ask Apex'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('Specialist popup keeps artwork and opens the selected service', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(themed(const HomeScreen()));
    await tester.pumpAndSettle();

    final icon = find.byKey(const ValueKey('home-specialist-Icon'));
    await tester.ensureVisible(icon);
    await tester.tap(icon);
    await tester.pumpAndSettle();
    expect(find.text('Branding & Brand Identity'), findsOneWidget);
    expect(find.text('View Icon Services'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();

    final knox = find.byKey(const ValueKey('home-specialist-Knox'));
    await tester.ensureVisible(knox);
    await tester.tap(knox);
    await tester.pumpAndSettle();
    expect(find.text('Social Media Design'), findsOneWidget);
    expect(find.text('View Knox Services'), findsOneWidget);
    await tester.tap(find.text('View Knox Services'));
    await tester.pumpAndSettle();
    expect(find.text('Social Media Design'), findsWidgets);
  });
}
