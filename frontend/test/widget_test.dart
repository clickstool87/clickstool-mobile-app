import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:clicksone_app/app/app_shell.dart';
import 'package:clicksone_app/app/clicksone_app.dart';
import 'package:clicksone_app/app/theme.dart';
import 'package:clicksone_app/features/messages/screens/conversation_detail_screen.dart';
import 'package:clicksone_app/features/messages/screens/messages_inbox_screen.dart';
import 'package:clicksone_app/features/profile/screens/profile_screen.dart';
import 'package:clicksone_app/features/auth/data/auth_repository.dart';
import 'package:clicksone_app/features/auth/screens/reset_password_screen.dart';
import 'package:clicksone_app/features/auth/validation/password_validator.dart';
import 'package:clicksone_app/core/api/api_client.dart';
import 'package:clicksone_app/shared/widgets/gradient_button.dart';

void main() {
  testWidgets('Get Started opens the Sign In screen', (tester) async {
    await tester.pumpWidget(const ClicksoneApp(testMode: true));

    expect(find.text('Clicksone'), findsOneWidget);
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();

    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Email address'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
  });

  testWidgets('Launch Sign in link opens Sign In and Back returns', (
    tester,
  ) async {
    await tester.pumpWidget(const ClicksoneApp(testMode: true));

    await tester.tap(find.text('Already have an account? Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);

    await tester.tap(find.byTooltip('Back to Launch'));
    await tester.pumpAndSettle();
    expect(find.text('Get Started'), findsOneWidget);
  });

  testWidgets('Android back from Sign In returns to Launch', (tester) async {
    await tester.pumpWidget(const ClicksoneApp(testMode: true));
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Get Started'), findsOneWidget);
    expect(find.text('Welcome back'), findsNothing);
  });

  testWidgets('Sign In validates email and required password', (tester) async {
    usePhoneScreen(tester);
    await tester.pumpWidget(const ClicksoneApp(testMode: true));
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(GradientButton, 'Sign In'));
    await tester.pump();
    expect(find.text('Email is required'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'not-an-email');
    await tester.enterText(find.byType(TextFormField).last, 'secret');
    await tester.tap(find.widgetWithText(GradientButton, 'Sign In'));
    await tester.pump();
    expect(find.text('Enter a valid email address'), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField).first,
      'person@example.com',
    );
    await tester.tap(find.widgetWithText(GradientButton, 'Sign In'));
    await tester.pump();
    expect(
      find.text('Sign in is ready for backend integration.'),
      findsOneWidget,
    );
  });

  testWidgets('Password visibility toggle changes the field mode', (
    tester,
  ) async {
    await tester.pumpWidget(const ClicksoneApp(testMode: true));
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();

    final passwordField = find.byType(EditableText).last;
    expect(tester.widget<EditableText>(passwordField).obscureText, isTrue);
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(tester.widget<EditableText>(passwordField).obscureText, isFalse);
  });

  testWidgets('Sign Up shows live password strength and requirements', (
    tester,
  ) async {
    await tester.pumpWidget(const ClicksoneApp(testMode: true));
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign Up'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(2), 'Ab1!');
    await tester.pump();
    expect(find.text('Medium'), findsOneWidget);
    expect(find.text('8 characters'), findsOneWidget);
    expect(find.text('uppercase'), findsOneWidget);
    expect(find.text('special character'), findsOneWidget);

    await tester.enterText(fields.at(2), 'Abcdef1!');
    await tester.pump();
    expect(find.text('Strong'), findsOneWidget);

    await tester.enterText(fields.at(3), 'Different1!');
    await tester.pump();
    expect(find.text('Passwords do not match'), findsOneWidget);
  });

  testWidgets('Reset Password uses the same live strength guidance', (
    tester,
  ) async {
    final auth = ApiAuthRepository(ApiClient(baseUrl: 'http://test'));
    await tester.pumpWidget(
      MaterialApp(
        home: ResetPasswordScreen(
          email: 'person@example.com',
          authRepository: auth,
        ),
      ),
    );

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(1), 'weak');
    await tester.pump();
    expect(find.text('Weak'), findsOneWidget);
    expect(passwordPolicy('Abcdef1!').isValid, isTrue);
    expect(passwordPolicy('Abcdef1!').strength, 'Strong');
  });

  testWidgets('Forgot Password validates email and returns to Sign In', (
    tester,
  ) async {
    usePhoneScreen(tester);
    await tester.pumpWidget(const ClicksoneApp(testMode: true));
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();
    expect(find.byType(CustomScrollView), findsOneWidget);

    await tester.tap(find.text('Forgot Password?'));
    await tester.pumpAndSettle();
    expect(find.text('Forgot Password'), findsOneWidget);
    expect(find.textContaining('Back to Sign In'), findsOneWidget);
    expect(find.byType(SingleChildScrollView), findsOneWidget);

    await tester.tap(find.text('Send Reset Link'));
    await tester.pump();
    expect(find.text('Email is required'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'not-an-email');
    await tester.tap(find.text('Send Reset Link'));
    await tester.pump();
    expect(find.text('Enter a valid email address'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'person@example.com');
    await tester.tap(find.text('Send Reset Link'));
    await tester.pump();
    expect(
      find.text('Reset email delivery is pending backend integration.'),
      findsOneWidget,
    );

    await tester.tap(find.textContaining('Back to Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('Messages search filters by name and preview', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ClicksoneTheme.light,
        home: const MessagesInboxScreen(),
      ),
    );

    expect(find.text('Messages'), findsOneWidget);
    expect(find.text('Clicks Team'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('messages-search')),
      'project update',
    );
    await tester.pump();
    expect(find.text('Clicks Team'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('messages-search')),
      'does not exist',
    );
    await tester.pump();
    expect(find.text('Clicks Team'), findsNothing);
    expect(find.text('No conversations found'), findsOneWidget);
  });

  testWidgets('Tapping a conversation opens its chat', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ClicksoneTheme.light,
        home: const MessagesInboxScreen(),
      ),
    );

    await tester.tap(find.text('Clicks Team'));
    await tester.pumpAndSettle();
    expect(find.byType(ConversationDetailScreen), findsOneWidget);
    expect(find.text('Online'), findsOneWidget);
  });

  testWidgets('Profile renders all demo services and switches tabs', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ClicksoneTheme.light,
        home: const MainShell(initialIndex: 3),
      ),
    );
    await tester.pump(); // Active Services reads the orders stream.

    // Figma has no "Profile" title in the header, only the nav label.
    expect(find.text('Profile'), findsOneWidget);
    expect(find.byKey(const ValueKey('profile-my-orders')), findsNothing);
    expect(find.text('Ayesha Khan'), findsOneWidget);
    expect(find.text('DEMO DATA'), findsOneWidget);
    expect(find.byType(ProfileServiceRow), findsNWidgets(4));
    expect(find.text('Logo & Brand Identity'), findsOneWidget);
    expect(find.text('Web Design & Dev'), findsOneWidget);
    expect(find.text('Social Media Design'), findsOneWidget);

    // The gear opens the full Settings page; back returns to Profile.
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Change Password'), findsOneWidget);
    expect(find.text('Logout'), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.text('Video Editing'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('nav-messages')));
    await tester.pumpAndSettle();
    expect(find.text('Clicks Team'), findsOneWidget);
  });

  testWidgets('Messages and Profile share the four-tab navigation shell', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: MainShell(initialIndex: 2)),
    );

    expect(find.byKey(const ValueKey('nav-home')), findsOneWidget);
    expect(find.byKey(const ValueKey('nav-services')), findsOneWidget);
    expect(find.byKey(const ValueKey('nav-messages')), findsOneWidget);
    expect(find.byKey(const ValueKey('nav-profile')), findsOneWidget);
    expect(find.text('Clicks Team'), findsOneWidget);
    final messagesLabel = tester.widget<Text>(
      find.descendant(
        of: find.byKey(const ValueKey('nav-messages')),
        matching: find.text('Messages'),
      ),
    );
    expect(messagesLabel.style?.color, ClicksoneColors.purple);

    await tester.tap(find.byKey(const ValueKey('nav-profile')));
    await tester.pumpAndSettle();
    expect(find.text('Ayesha Khan'), findsOneWidget);
    final profileLabel = tester.widget<Text>(
      find.descendant(
        of: find.byKey(const ValueKey('nav-profile')),
        matching: find.text('Profile'),
      ),
    );
    expect(profileLabel.style?.color, ClicksoneColors.purple);

    await tester.tap(find.byKey(const ValueKey('nav-messages')));
    await tester.pumpAndSettle();
    expect(find.text('Clicks Team'), findsOneWidget);
  });

  testWidgets('Named Messages and Profile routes mount inside MainShell', (
    tester,
  ) async {
    await tester.pumpWidget(const ClicksoneApp(testMode: true));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));

    navigator.pushNamed('/messages');
    await tester.pumpAndSettle();
    expect(find.text('Clicks Team'), findsOneWidget);
    expect(find.byKey(const ValueKey('nav-messages')), findsOneWidget);

    navigator.pushNamed('/profile');
    await tester.pumpAndSettle();
    expect(find.text('Ayesha Khan'), findsOneWidget);
    expect(find.byKey(const ValueKey('nav-profile')), findsOneWidget);
  });

  testWidgets('Forgot Password header arrow returns to Sign In', (
    tester,
  ) async {
    await tester.pumpWidget(const ClicksoneApp(testMode: true));
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Forgot Password?'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Back to Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
  });
}

/// The auth screens use Figma's phone sizes, so test them on a phone-sized
/// screen (iPhone 15) instead of the 800x600 default.
void usePhoneScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(1179, 2556);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}
