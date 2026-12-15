import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app/pending_tab_screen.dart';
import 'core/theme/dark_mode.dart';
import 'features/services/screens/services_screen.dart';
import 'shared/widgets/app_bottom_navigation.dart';

/// Runs only Zainab's part: the Services screen and the service details
/// screens. Home, Messages and Profile are empty placeholders.
///
/// Run with: flutter run -t lib/main_services.dart
///
/// Dark mode follows the phone's setting (Settings > Developer > Dark
/// Appearance on the simulator).
final themeController = ThemeController();

void main() => runApp(const ServicesOnlyApp());

class ServicesOnlyApp extends StatelessWidget {
  const ServicesOnlyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ThemedApp(
      controller: themeController,
      builder: (theme, darkTheme, mode) => MaterialApp(
        title: 'Clicksone – Services',
        debugShowCheckedModeBanner: false,
        theme: theme,
        darkTheme: darkTheme,
        themeMode: mode,
        home: const ServicesOnlyShell(),
      ),
    );
  }
}

class ServicesOnlyShell extends StatefulWidget {
  const ServicesOnlyShell({super.key});

  @override
  State<ServicesOnlyShell> createState() => _ServicesOnlyShellState();
}

class _ServicesOnlyShellState extends State<ServicesOnlyShell> {
  /// Services is tab 1 in [AppBottomNavigation].
  int _currentIndex = 1;

  static const _tabs = [
    PendingTabScreen(title: 'Home'),
    ServicesScreen(),
    PendingTabScreen(title: 'Messages'),
    PendingTabScreen(title: 'Profile'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Matches the white nav bar behind the home indicator.
      backgroundColor: Colors.white,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: IndexedStack(
          index: _currentIndex,
          children: [
            for (var i = 0; i < _tabs.length; i++)
              // Pause the carousel while another tab is showing.
              TickerMode(enabled: i == _currentIndex, child: _tabs[i]),
          ],
        ),
      ),
      bottomNavigationBar: AppBottomNavigation(
        currentIndex: _currentIndex,
        onSelected: (index) => setState(() => _currentIndex = index),
      ),
    );
  }
}
