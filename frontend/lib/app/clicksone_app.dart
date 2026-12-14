import 'package:flutter/material.dart';

import '../core/api/api_client.dart';
import '../core/session/session_store.dart';
import '../features/auth/screens/launch_screen.dart';
import 'auth_required_screen.dart';
import 'app_shell.dart';
import 'session_gate.dart';
import 'theme.dart';

class ClicksoneApp extends StatelessWidget {
  const ClicksoneApp({this.testMode = false, super.key});

  final bool testMode;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Clicksone',
      debugShowCheckedModeBanner: false,
      theme: ClicksoneTheme.light,
      home: testMode
          ? const LaunchScreen()
          : SessionGate(api: ApiClient(), sessionStore: SessionStore()),
      routes: {
        '/messages': (_) => testMode
            ? const MainShell(initialIndex: 2)
            : const AuthRequiredScreen(),
        '/profile': (_) => testMode
            ? const MainShell(initialIndex: 3)
            : const AuthRequiredScreen(),
      },
    );
  }
}
