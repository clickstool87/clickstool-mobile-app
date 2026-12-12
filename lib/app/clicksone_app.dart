import 'package:flutter/material.dart';

import '../features/auth/screens/launch_screen.dart';
import 'app_shell.dart';
import 'theme.dart';

class ClicksoneApp extends StatelessWidget {
  const ClicksoneApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Clicksone',
      debugShowCheckedModeBanner: false,
      theme: ClicksoneTheme.light,
      home: const LaunchScreen(),
      routes: {
        '/messages': (_) => const MainShell(initialIndex: 2),
        '/profile': (_) => const MainShell(initialIndex: 3),
      },
    );
  }
}
