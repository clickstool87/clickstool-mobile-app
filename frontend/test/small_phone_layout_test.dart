import 'package:clicksone_app/core/theme/app_themes.dart';
import 'package:clicksone_app/features/auth/screens/forgot_password_screen.dart';
import 'package:clicksone_app/features/auth/screens/launch_screen.dart';
import 'package:clicksone_app/features/auth/screens/sign_in_screen.dart';
import 'package:clicksone_app/features/messages/models/conversation.dart';
import 'package:clicksone_app/features/messages/screens/conversation_detail_screen.dart';
import 'package:clicksone_app/features/messages/screens/messages_inbox_screen.dart';
import 'package:clicksone_app/features/profile/screens/profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Phones from the smallest iPhone SE to a large iPhone. A layout overflow
/// on any of them fails the test.
const phones = {
  'iPhone SE 1st gen': Size(320, 568),
  'iPhone SE': Size(375, 667),
  'iPhone XS': Size(375, 812),
  'iPhone Pro Max': Size(430, 932),
};

void main() {
  for (final MapEntry(key: name, value: size) in phones.entries) {
    testWidgets('Auth screens fit on $name', (tester) async {
      tester.view.physicalSize = size * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      Future<void> show(Widget screen) async {
        await tester.pumpWidget(
          MaterialApp(theme: AppThemes.light, home: screen),
        );
        await tester.pumpAndSettle();
      }

      await show(const LaunchScreen());
      expect(find.text('Get Started'), findsOneWidget);

      await show(const SignInScreen());
      expect(find.text('Welcome back'), findsOneWidget);
      // Sign Up tab on the same page.
      await tester.tap(find.text('Sign Up'));
      await tester.pumpAndSettle();
      expect(find.text('Create Account'), findsOneWidget);

      await show(const ForgotPasswordScreen());
      expect(find.text('Send Reset Link'), findsOneWidget);

      await show(const ForgotPasswordScreen(changePassword: true));
      expect(find.text('Change Password'), findsOneWidget);
    });

    testWidgets('Messages, chat and Profile fit on $name', (tester) async {
      tester.view.physicalSize = size * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      Future<void> show(Widget screen) async {
        await tester.pumpWidget(
          MaterialApp(theme: AppThemes.light, home: screen),
        );
        await tester.pumpAndSettle();
      }

      await show(const MessagesInboxScreen());
      expect(find.text('Clicks Team'), findsOneWidget);

      await show(
        ConversationDetailScreen(conversation: demoConversations.first),
      );
      expect(find.text('Type a message...'), findsOneWidget);

      await show(const ProfileScreen());
      expect(find.text('Active Services'), findsOneWidget);
    });
  }
}
