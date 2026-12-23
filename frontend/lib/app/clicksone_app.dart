import 'package:flutter/material.dart';

import '../core/api/api_client.dart';
import '../core/session/session_store.dart';
import '../core/theme/page_transitions.dart';
import '../core/theme/dark_mode.dart';
import '../features/auth/screens/launch_screen.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/auth/screens/reset_password_screen.dart';
import 'auth_required_screen.dart';
import 'app_shell.dart';
import 'session_gate.dart';

/// The app's light/dark/system choice, saved on the device. The Dark Mode
/// switch in Settings changes it.
final appThemeController = ThemeController(storage: DeviceThemeModeStorage());

class ClicksoneApp extends StatelessWidget {
  const ClicksoneApp({
    this.testMode = false,
    this.offlineMode = false,
    this.themeController,
    super.key,
  });

  final bool testMode;
  final bool offlineMode;

  /// Tests can pass their own; the app uses [appThemeController].
  final ThemeController? themeController;

  @override
  Widget build(BuildContext context) {
    return ThemedApp(
      controller: themeController ?? appThemeController,
      builder: (theme, darkTheme, mode) => _app(theme, darkTheme, mode),
    );
  }

  Widget _app(ThemeData theme, ThemeData darkTheme, ThemeMode mode) {
    return MaterialApp(
      title: 'Clicksone',
      debugShowCheckedModeBanner: false,
      theme: theme,
      darkTheme: darkTheme,
      themeMode: mode,
      // Remembers where the finger touched, so pages can open out of it.
      builder: (context, child) => TapOrigin.tracker(child!),
      home: testMode
          ? const LaunchScreen()
          : offlineMode
          ? const MainShell()
          : SessionGate(api: ApiClient(), sessionStore: SessionStore()),
      routes: {
        '/messages': (_) => testMode
            ? const MainShell(initialIndex: 2)
            : const AuthRequiredScreen(),
        '/profile': (_) => testMode
            ? const MainShell(initialIndex: 3)
            : const AuthRequiredScreen(),
      },
      onGenerateRoute: (settings) {
        final uri = Uri.tryParse(settings.name ?? '');
        if (uri?.path == '/reset-password') {
          final api = ApiClient();
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => ResetPasswordScreen(
              email: uri?.queryParameters['email'] ?? '',
              initialToken: uri?.queryParameters['token'],
              authRepository: ApiAuthRepository(api),
            ),
          );
        }
        return null;
      },
    );
  }
}
