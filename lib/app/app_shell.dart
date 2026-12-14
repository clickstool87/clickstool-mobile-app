import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../features/messages/screens/messages_inbox_screen.dart';
import '../features/profile/screens/profile_screen.dart';
import '../features/services/screens/services_screen.dart';
import '../shared/widgets/app_bottom_navigation.dart';
import 'pending_tab_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({this.initialIndex = 0, super.key});

  final int initialIndex;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late int _currentIndex = widget.initialIndex;

  static const _tabs = [
    PendingTabScreen(title: 'Home'),
    ServicesScreen(),
    MessagesInboxScreen(),
    ProfileScreen(),
  ];

  void _selectTab(int index) {
    if (index == _currentIndex) return;
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Dark status bar icons by default (light tabs); a tab such as
      // Services can still ask for light icons with its own region.
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: IndexedStack(
          index: _currentIndex,
          children: [
            for (var i = 0; i < _tabs.length; i++)
              // Pause animations on tabs that are not showing.
              TickerMode(enabled: i == _currentIndex, child: _tabs[i]),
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
