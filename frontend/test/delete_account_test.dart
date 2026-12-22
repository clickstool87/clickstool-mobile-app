import 'dart:convert';

import 'package:clicksone_app/core/api/api_client.dart';
import 'package:clicksone_app/core/firebase/cloud_account.dart';
import 'package:clicksone_app/features/profile/screens/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'settings_and_home_test.dart' show themed;

Future<void> _openDelete(WidgetTester tester) async {
  final row = find.byKey(const ValueKey('settings-delete-account'));
  await tester.ensureVisible(row);
  await tester.pumpAndSettle();
  await tester.tap(row);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Delete Account asks "Are you sure?" and Cancel keeps it', (
    tester,
  ) async {
    var deleted = 0;
    await tester.pumpWidget(
      themed(
        SettingsScreen(
          name: 'Ayesha Khan',
          email: 'demo@clicksone.dev',
          onSignOut: () async {},
          onDeleteAccount: ({String? password}) async => deleted++,
        ),
      ),
    );
    await _openDelete(tester);
    expect(find.text('Delete your account?'), findsOneWidget);
    expect(
      find.textContaining('Are you sure you want to delete your account?'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('cancel-delete-account')));
    await tester.pumpAndSettle();
    expect(deleted, 0);
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  testWidgets('Confirming deletes the account', (tester) async {
    var deleted = 0;
    await tester.pumpWidget(
      themed(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => SettingsScreen(
                  name: 'Ayesha Khan',
                  email: 'demo@clicksone.dev',
                  onSignOut: () async {},
                  onDeleteAccount: ({String? password}) async => deleted++,
                ),
              ),
            ),
            child: const Text('Open settings'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open settings'));
    await tester.pumpAndSettle();
    await _openDelete(tester);
    await tester.tap(find.byKey(const ValueKey('confirm-delete-account')));
    await tester.pumpAndSettle();
    expect(deleted, 1);
    // Back on the first screen (the app then shows Sign In).
    expect(find.text('Open settings'), findsOneWidget);
  });

  testWidgets('A failed delete says so and stays in Settings', (tester) async {
    await tester.pumpWidget(
      themed(
        SettingsScreen(
          name: 'Ayesha Khan',
          email: 'demo@clicksone.dev',
          onSignOut: () async {},
          onDeleteAccount: ({String? password}) async =>
              throw const ApiException(
                'Could not delete your account right now. Please try again.',
              ),
        ),
      ),
    );
    await _openDelete(tester);
    await tester.tap(find.byKey(const ValueKey('confirm-delete-account')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not delete your account'), findsWidgets);
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  test('The app asks the API to delete the account', () async {
    late http.Request sent;
    final api = ApiClient(
      baseUrl: 'http://test',
      client: MockClient((request) async {
        sent = request;
        return http.Response(
          jsonEncode({'message': 'Your account has been deleted.'}),
          200,
        );
      }),
    );
    await api.deleteAccount('token-1');
    expect(sent.method, 'DELETE');
    expect(sent.url.path, '/api/v1/auth/account');
    expect(sent.headers['Authorization'], 'Bearer token-1');
  });

  testWidgets('When Firebase needs it, the password is asked, then the '
      'account is deleted', (tester) async {
    final passwords = <String?>[];
    await tester.pumpWidget(
      themed(
        SettingsScreen(
          name: 'Ayesha Khan',
          email: 'demo@clicksone.dev',
          onSignOut: () async {},
          onDeleteAccount: ({String? password}) async {
            passwords.add(password);
            if (password == null) throw const PasswordNeeded();
          },
        ),
      ),
    );
    await _openDelete(tester);
    await tester.tap(find.byKey(const ValueKey('confirm-delete-account')));
    await tester.pumpAndSettle();
    expect(find.text('Enter your password'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('delete-account-password')),
      'secret-1',
    );
    await tester.tap(find.byKey(const ValueKey('delete-account-password-ok')));
    await tester.pumpAndSettle();
    expect(passwords, [null, 'secret-1']);
  });
}
