import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:clicksone_app/core/theme/app_themes.dart';
import 'package:clicksone_app/core/api/api_client.dart';
import 'package:clicksone_app/shared/widgets/app_alert.dart';

void main() {
  test('Too many attempts shows a clear wait message', () {
    // The server's own text is shown as it is.
    expect(
      friendlyError(
        const ApiException(
          'Too many attempts. Please wait 15 minutes and try again.',
          statusCode: 429,
        ),
      ),
      'Too many attempts. Please wait 15 minutes and try again.',
    );
    // A 429 without text still says what to do.
    expect(
      friendlyError(const ApiException('', statusCode: 429)),
      'Too many attempts. Please wait a few minutes and try again.',
    );
  });

  test('errors read as plain sentences', () {
    expect(
      friendlyError(const ApiException('Invalid email or password')),
      'Incorrect email or password. Please try again.',
    );
    expect(
      friendlyError(const ApiException('Unable to reach Clicksone API.')),
      contains('Check your internet connection'),
    );
    expect(
      friendlyError(const ApiException('Invalid or expired token')),
      'Your session has ended. Please sign in again.',
    );
    expect(
      friendlyError(FirebaseAuthException(code: 'too-many-requests')),
      'Too many attempts. Please wait a moment and try again.',
    );
    expect(
      friendlyError(Exception('Something odd {"trace": 1}')),
      'Something went wrong. Please try again.',
    );
    // Our own short messages stay as they are, without "Exception:".
    expect(
      friendlyError(const ApiException('Please wait 42 seconds.')),
      'Please wait 42 seconds.',
    );
  });

  test('API form errors name the field', () {
    expect(
      validationMessage([
        {
          'type': 'string_too_short',
          'loc': ['body', 'password'],
          'msg': 'String should have at least 8 characters',
          'ctx': {'min_length': 8},
        },
      ]),
      'Password must be at least 8 characters.',
    );
    expect(
      validationMessage([
        {
          'type': 'value_error',
          'loc': ['body', 'email'],
          'msg': 'value is not a valid email address',
        },
      ]),
      'Enter a valid email address.',
    );
    expect(validationMessage('not a list'), isNull);
  });

  testWidgets('an error shows in a red box with an icon', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppThemes.light,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showAppAlert(context, 'Incorrect password.'),
              child: const Text('go'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();

    expect(find.text('Incorrect password.'), findsOneWidget);
    expect(find.byKey(const ValueKey('app-alert')), findsOneWidget);
    expect(find.byIcon(Icons.error_rounded), findsOneWidget);
    final box = tester.widget<Container>(
      find.byKey(const ValueKey('app-alert')),
    );
    final border = (box.decoration! as BoxDecoration).border! as Border;
    expect(border.top.color.r, greaterThan(border.top.color.g));
  });
}
