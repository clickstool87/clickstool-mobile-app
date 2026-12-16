import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/api/api_client.dart';
import '../core/theme/app_colors.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/home/screens/home_screen.dart';
import '../features/messages/data/firestore_notifications.dart';
import '../features/messages/data/messages_repository.dart';
import '../features/messages/models/app_notification.dart';
import '../features/messages/screens/messages_inbox_screen.dart';
import '../features/profile/data/profile_repository.dart';
import '../features/profile/screens/profile_screen.dart';
import '../features/services/screens/services_screen.dart';
import '../shared/widgets/app_bottom_navigation.dart';

class MainShell extends StatefulWidget {
  const MainShell({
    this.initialIndex = 0,
    this.api,
    this.accessToken,
    this.authRepository,
    this.onSignOut,
    super.key,
  });

  final int initialIndex;
  final ApiClient? api;
  final String? accessToken;

  /// Passed to Settings for Change Password and Logout.
  final AuthRepository? authRepository;
  final Future<void> Function()? onSignOut;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late int _currentIndex = widget.initialIndex;

  @override
  void initState() {
    super.initState();
    // The bell shows the user's Firestore notifications when signed in to
    // Firebase; otherwise the labelled sample ones stay.
    FirestoreNotifications.start(appNotifications);
  }

  void _selectTab(int index) {
    if (index == _currentIndex) return;
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final messages = widget.api != null && widget.accessToken != null
        ? MessagesRepository.forSession(widget.api!, widget.accessToken!)
        : null;
    MessagesRepository.current = messages;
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
              HomeScreen(
                profileRepository: profile,
                messagesRepository: messages,
              ),
              const ServicesScreen(),
              MessagesInboxScreen(repository: messages),
              ProfileScreen(
                repository: profile,
                authRepository: widget.authRepository,
                messagesRepository: messages,
                onSignOut: widget.onSignOut,
              ),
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
