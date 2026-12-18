import 'package:clicksone_app/core/theme/app_themes.dart';
import 'package:clicksone_app/features/auth/screens/launch_screen.dart';
import 'package:clicksone_app/features/auth/screens/sign_in_screen.dart';
import 'package:clicksone_app/features/auth/screens/sign_up_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Sign In and Sign Up swap fields on the same page', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(theme: AppThemes.light, home: const LaunchScreen()),
    );

    await tester.tap(find.text('Already have an account? Sign in'));
    await tester.pumpAndSettle();
    final signInRoute = ModalRoute.of(
      tester.element(find.byType(SignInScreen)),
    );
    await tester.enterText(find.byType(TextFormField).first, 'me@example.com');

    // Sign Up tab: same page, sign-up fields, new title.
    await tester.tap(find.text('Sign Up'));
    await tester.pumpAndSettle();
    expect(find.byType(SignUpForm), findsOneWidget);
    expect(find.byType(SignUpScreen), findsNothing);
    expect(find.text('Full name'), findsOneWidget);
    expect(find.text('Create your account'), findsOneWidget);
    expect(
      ModalRoute.of(tester.element(find.byType(SignUpForm))),
      same(signInRoute),
    );

    // Sign In tab: back to the sign-in fields, still holding the email.
    await tester.tap(find.text('Sign In').first);
    await tester.pumpAndSettle();
    expect(find.byType(SignUpForm), findsNothing);
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('me@example.com'), findsOneWidget);

    // The link under the sign-up form also switches back in place.
    await tester.tap(find.text('Sign Up'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Already have an account? Sign In'));
    await tester.pumpAndSettle();
    expect(find.byType(SignUpForm), findsNothing);

    // System back on the Sign Up tab returns to Sign In, not the launch page.
    await tester.tap(find.text('Sign Up'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(SignInScreen), findsOneWidget);
    expect(find.byType(SignUpForm), findsNothing);

    // The back arrow on Sign In goes to the launch screen.
    await tester.tap(find.byTooltip('Back to Launch'));
    await tester.pumpAndSettle();
    expect(find.byType(SignInScreen), findsNothing);
    expect(find.byType(LaunchScreen), findsOneWidget);
  });
}
