import 'package:flutter/material.dart';

import '../core/api/api_client.dart';
import '../features/messages/data/messages_repository.dart';
import '../features/messages/screens/messages_inbox_screen.dart';
import '../features/profile/data/profile_repository.dart';
import '../features/profile/screens/profile_screen.dart';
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
      body: IndexedStack(
        index: _currentIndex,
        children: [
          const PendingTabScreen(title: 'Home'),
          const PendingTabScreen(title: 'Services'),
          MessagesInboxScreen(repository: messages),
          ProfileScreen(repository: profile),
        ],
      ),
      bottomNavigationBar: AppBottomNavigation(
        currentIndex: _currentIndex,
        onSelected: _selectTab,
      ),
    );
  }
}
