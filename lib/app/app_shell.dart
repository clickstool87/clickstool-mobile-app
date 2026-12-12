import 'package:flutter/material.dart';

import '../features/messages/screens/messages_inbox_screen.dart';
import '../features/profile/screens/profile_screen.dart';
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

  void _selectTab(int index) {
    if (index == _currentIndex) return;
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: const [
          PendingTabScreen(title: 'Home'),
          PendingTabScreen(title: 'Services'),
          MessagesInboxScreen(),
          ProfileScreen(),
        ],
      ),
      bottomNavigationBar: AppBottomNavigation(
        currentIndex: _currentIndex,
        onSelected: _selectTab,
      ),
    );
  }
}
