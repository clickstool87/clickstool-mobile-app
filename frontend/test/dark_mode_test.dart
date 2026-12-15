import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:clicksone_app/app/app_shell.dart';
import 'package:clicksone_app/core/theme/dark_mode.dart';
import 'package:clicksone_app/features/auth/data/auth_repository.dart';
import 'package:clicksone_app/features/auth/screens/sign_up_screen.dart';
import 'package:clicksone_app/features/auth/screens/verify_email_screen.dart';
import 'package:clicksone_app/features/services/theme/service_colors.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:clicksone_app/features/messages/screens/messages_inbox_screen.dart';
import 'package:clicksone_app/features/profile/screens/profile_screen.dart';
import 'package:clicksone_app/features/services/data/services_data.dart';
import 'package:clicksone_app/features/services/screens/service_detail_screen.dart';

/// A small app wired exactly as DARK_MODE.md describes.
Widget themedApp(ThemeController controller, Widget home) {
  return ThemedApp(
    controller: controller,
    builder: (theme, darkTheme, mode) => MaterialApp(
      theme: theme,
      darkTheme: darkTheme,
      themeMode: mode,
      home: home,
    ),
  );
}

class _ColorProbe extends StatelessWidget {
  const _ColorProbe();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          Text('bg ${context.colors.background.toARGB32()}'),
          const DarkModeTile(),
          const ThemeModePicker(),
        ],
      ),
    );
  }
}

void main() {
  testWidgets('Dark mode tile switches the colours and back', (tester) async {
    final controller = ThemeController(initialMode: ThemeMode.light);
    await tester.pumpWidget(themedApp(controller, const _ColorProbe()));

    expect(
      find.text('bg ${AppColors.light.background.toARGB32()}'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('dark-mode-switch')));
    await tester.pumpAndSettle();
    expect(controller.mode, ThemeMode.dark);
    expect(
      find.text('bg ${AppColors.dark.background.toARGB32()}'),
      findsOneWidget,
    );

    await tester.tap(find.text('Dark Mode'));
    await tester.pumpAndSettle();
    expect(controller.mode, ThemeMode.light);
  });

  testWidgets('Picker can follow the phone setting', (tester) async {
    final controller = ThemeController(initialMode: ThemeMode.dark);
    await tester.pumpWidget(themedApp(controller, const _ColorProbe()));

    await tester.tap(find.text('System'));
    await tester.pumpAndSettle();
    expect(controller.mode, ThemeMode.system);
  });

  test('Saved mode is loaded at start', () async {
    final storage = MemoryThemeModeStorage();
    await storage.write(ThemeMode.dark);
    final controller = ThemeController(storage: storage);
    await controller.load();
    expect(controller.mode, ThemeMode.dark);
  });

  testWidgets('Service details use dark colours in dark mode', (tester) async {
    final controller = ThemeController(initialMode: ThemeMode.dark);
    await tester.pumpWidget(
      themedApp(controller, ServiceDetailScreen(service: servicesData.first)),
    );
    await tester.pump(const Duration(milliseconds: 300));

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(scaffold.backgroundColor, AppColors.dark.surface);
    expect(find.text('Order Now'), findsOneWidget);
  });

  testWidgets('Screens without ThemedApp fall back to light colours', (
    tester,
  ) async {
    late AppColors colors;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            colors = context.colors;
            return const SizedBox();
          },
        ),
      ),
    );
    expect(colors, same(AppColors.light));
  });

  testWidgets("Profile's Settings gear switches Zubaria's screens to dark", (
    tester,
  ) async {
    final controller = ThemeController(initialMode: ThemeMode.light);
    await tester.pumpWidget(
      themedApp(controller, const MainShell(initialIndex: 3)),
    );
    await tester.pumpAndSettle();

    Color profileBackground() => tester
        .widget<Scaffold>(
          // Settings is a full page now, so Profile sits offstage under it.
          find.descendant(
            of: find.byType(ProfileScreen, skipOffstage: false),
            matching: find.byType(Scaffold, skipOffstage: false),
          ),
        )
        .backgroundColor!;
    expect(profileBackground(), AppColors.light.background);

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DarkModeTile));
    await tester.pumpAndSettle();

    expect(controller.mode, ThemeMode.dark);
    expect(profileBackground(), AppColors.dark.background);

    // Messages, another of her tabs, follows too.
    final messages = tester.widget<Scaffold>(
      find.descendant(
        of: find.byType(MessagesInboxScreen, skipOffstage: false),
        matching: find.byType(Scaffold, skipOffstage: false),
      ),
    );
    expect(messages.backgroundColor, AppColors.dark.background);
  });

  test('The dark mode choice is saved and loaded on the next launch', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final first = ThemeController(storage: DeviceThemeModeStorage());
    await first.setMode(ThemeMode.dark);

    // A new controller, like the app starting again.
    final next = ThemeController(storage: DeviceThemeModeStorage());
    expect(next.mode, ThemeMode.system);
    await next.load();
    expect(next.mode, ThemeMode.dark);
  });

  testWidgets('Sign Up and Verify Email cards turn dark in dark mode', (
    tester,
  ) async {
    Color cardColour(String text) {
      final card = tester.widget<Container>(
        find
            .ancestor(
              of: find.text(text),
              matching: find.byWidgetPredicate(
                (w) =>
                    w is Container &&
                    w.decoration is BoxDecoration &&
                    (w.decoration! as BoxDecoration).borderRadius ==
                        const BorderRadius.vertical(top: Radius.circular(24)),
              ),
            )
            .first,
      );
      return (card.decoration! as BoxDecoration).color!;
    }

    final dark = ThemeController(initialMode: ThemeMode.dark);
    await tester.pumpWidget(themedApp(dark, const SignUpScreen()));
    await tester.pump();
    expect(cardColour('Full name'), AppColors.dark.surface);

    await tester.pumpWidget(
      themedApp(
        dark,
        VerifyEmailScreen(
          email: 'test@example.com',
          authRepository: _FakeAuth(),
          codeJustSent: false,
        ),
      ),
    );
    await tester.pump();
    expect(cardColour('Verify your email'), AppColors.dark.surface);
    await tester.pumpWidget(const SizedBox());
  });

  test('Purple text is lighter in dark mode and unchanged in light', () {
    expect(AppColors.light.accentText, AppColors.light.primary);
    expect(AppColors.dark.accentText, isNot(AppColors.dark.primary));
  });

  test('Buttons use dark text on light colours and white on dark ones', () {
    expect(readableOn(const Color(0xFF5FD3A8)), isNot(Colors.white)); // mint
    expect(readableOn(const Color(0xFFFFC21A)), isNot(Colors.white)); // gold
    expect(readableOn(const Color(0xFF6732FF)), Colors.white); // purple
    expect(readableOn(const Color(0xFFC8334F)), Colors.white); // red
    expect(readableOn(const Color(0xFFF0714F)), Colors.white); // orange
  });
}

class _FakeAuth implements AuthRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
