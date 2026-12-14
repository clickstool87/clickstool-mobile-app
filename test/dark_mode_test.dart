import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:clicksone_app/core/theme/dark_mode.dart';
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
}
