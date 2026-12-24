// TEMPORARY – for previewing without Zubaria's backend. Delete this file to
// undo. Nothing else in the app was changed for it.
//
// Run with: flutter run -t lib/main_no_login.dart
//
// Sign In accepts any email and password and opens the app with demo data
// (Messages and Profile show their sample content).
import 'package:flutter/material.dart';

import 'app/app_shell.dart';
import 'app/clicksone_app.dart';
import 'core/theme/dark_mode.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/auth/models/auth_session.dart';
import 'features/auth/screens/launch_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await appThemeController.load();
  runApp(const _NoLoginApp());
}

class _AnyPasswordAuth implements AuthRepository {
  @override
  Future<AuthSession> signIn(String email, String password) async =>
      AuthSession(
        accessToken: 'preview',
        user: AuthUser(id: 0, email: email, name: 'Preview'),
      );

  @override
  Future<SignUpResult> signUp(
    String name,
    String email,
    String password,
  ) async => SignUpResult(
    user: AuthUser(id: 0, email: email, name: name),
    message: 'Preview: any code works.',
  );

  @override
  Future<String> verifyEmail(String email, String code) async =>
      'Email verified (preview).';

  @override
  Future<String> resendVerificationCode(String email) async =>
      'Code sent (preview).';

  @override
  Future<AuthSession> signInWithGoogle() async => AuthSession(
    accessToken: 'preview',
    user: AuthUser(id: 0, email: 'google@preview.dev', name: 'Preview'),
  );

  @override
  Future<void> requestPasswordReset(String email) async {}

  @override
  Future<void> confirmPasswordReset(String token, String password) async {}
}

class _NoLoginApp extends StatefulWidget {
  const _NoLoginApp();

  @override
  State<_NoLoginApp> createState() => _NoLoginAppState();
}

class _NoLoginAppState extends State<_NoLoginApp> {
  bool _signedIn = false;

  @override
  Widget build(BuildContext context) {
    return ThemedApp(
      controller: appThemeController,
      builder: (theme, darkTheme, mode) => MaterialApp(
        title: 'Clicksone (no login)',
        debugShowCheckedModeBanner: false,
        theme: theme,
        darkTheme: darkTheme,
        themeMode: mode,
        home: _signedIn
            ? const MainShell()
            : LaunchScreen(
                authRepository: _AnyPasswordAuth(),
                onAuthenticated: (_) => setState(() => _signedIn = true),
              ),
      ),
    );
  }
}
