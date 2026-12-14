import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/api/api_client.dart';
import '../core/theme/app_colors.dart';
import '../features/messages/data/messages_repository.dart';
import '../features/messages/screens/messages_inbox_screen.dart';
import '../features/profile/data/profile_repository.dart';
import '../features/profile/screens/profile_screen.dart';
import '../features/services/screens/services_screen.dart';
import '../shared/widgets/app_bottom_navigation.dart';
import 'pending_tab_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({
    this.initialIndex = 0,
    this.api,
    this.accessToken,
    super.key,
  });

  final int initialIndex;
  final ApiClient? api;
  final String? accessToken;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late int _currentIndex = widget.initialIndex;

  void _selectTab(int index) {
    if (index == _currentIndex) return;
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final messages = widget.api != null && widget.accessToken != null
        ? MessagesRepository(widget.api!, widget.accessToken!)
        : null;
    final profile = widget.api != null && widget.accessToken != null
        ? ProfileRepository(widget.api!, widget.accessToken!)
        : null;
    return Scaffold(
      // Behind the nav bar and home indicator.
      backgroundColor: context.colors.surface,
      // Status bar icons follow light/dark mode; a tab such as Services can
      // still ask for light icons with its own region.
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: context.colors.statusBar,
        child: IndexedStack(
          index: _currentIndex,
          children: [
            for (final (i, tab) in [
              const PendingTabScreen(title: 'Home'),
              const ServicesScreen(),
              MessagesInboxScreen(repository: messages),
              ProfileScreen(repository: profile),
            ].indexed)
              // Pause animations on tabs that are not showing.
              TickerMode(enabled: i == _currentIndex, child: tab),
          ],
        ),
      ),
      bottomNavigationBar: AppBottomNavigation(
        currentIndex: _currentIndex,
        onSelected: _selectTab,
      ),
    );
  }
}
