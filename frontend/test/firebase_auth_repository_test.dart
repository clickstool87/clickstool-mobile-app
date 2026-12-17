import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:clicksone_app/core/api/api_client.dart';
import 'package:clicksone_app/features/auth/data/firebase_auth_repository.dart';

class FakeIdentity implements FirebaseIdentityClient {
  final calls = <String>[];
  final signInErrors = <FirebaseAuthException>[];

  @override
  Future<String> signIn(String email, String password) async {
    calls.add('signIn');
    if (signInErrors.isNotEmpty) throw signInErrors.removeAt(0);
    return 'firebase-id-token-signin';
  }

  @override
  Future<String> signInWithGoogle() async {
    calls.add('google');
    return 'firebase-id-token-google';
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    calls.add('reset');
    if (resetError != null) throw resetError!;
  }

  FirebaseAuthException? resetError;

  @override
  Future<void> signOut() async => calls.add('signOut');
}

const _user = {'id': 9, 'email': 'new@example.com', 'name': 'New'};

({FirebaseAuthRepository repo, FakeIdentity identity, List<http.Request> sent})
build(http.Response Function(http.Request) reply) {
  final sent = <http.Request>[];
  final client = MockClient((request) async {
    sent.add(request);
    return reply(request);
  });
  final identity = FakeIdentity();
  final repo = FirebaseAuthRepository(
    api: ApiClient(baseUrl: 'http://api', client: client),
    identity: identity,
  );
  return (repo: repo, identity: identity, sent: sent);
}

void main() {
  test('Sign Up only goes to FastAPI: nothing is saved in Firebase', () async {
    final t = build(
      (_) => http.Response(
        jsonEncode({'message': 'ok', 'user': _user, 'code_sent': true}),
        201,
      ),
    );
    final result = await t.repo.signUp('New', 'new@example.com', 'Pass!2345');
    expect(result.user.email, 'new@example.com');
    expect(t.sent.single.url.path, '/api/v1/auth/signup');
    final body = jsonDecode(t.sent.single.body) as Map<String, dynamic>;
    expect(body.keys, unorderedEquals(['name', 'email', 'password']));
    expect(t.identity.calls, isEmpty);
  });

  test('Google sign-in is swapped for a Clicksone session and stays signed '
      'in to Firebase', () async {
    final t = build(
      (_) => http.Response(
        jsonEncode({'access_token': 'clicksone-google', 'user': _user}),
        200,
      ),
    );
    final session = await t.repo.signInWithGoogle();
    expect(session.accessToken, 'clicksone-google');
    expect(t.sent.single.url.path, '/api/v1/auth/firebase/session');
    final body = jsonDecode(t.sent.single.body) as Map<String, dynamic>;
    expect(body['id_token'], 'firebase-id-token-google');
    expect(t.identity.calls, ['google']);
  });

  test('A refused Google sign-in signs out of Firebase', () async {
    final t = build(
      (_) => http.Response(jsonEncode({'detail': 'exists'}), 409),
    );
    await expectLater(t.repo.signInWithGoogle(), throwsA(isA<ApiException>()));
    expect(t.identity.calls, ['google', 'signOut']);
  });

  test('Firebase Sign In is swapped for a Clicksone session and stays signed '
      'in to Firebase', () async {
    final t = build(
      (_) => http.Response(
        jsonEncode({
          'access_token': 'clicksone',
          'user': _user,
          'firebase': true,
        }),
        200,
      ),
    );
    final session = await t.repo.signIn('new@example.com', 'Pass!2345');
    expect(session.accessToken, 'clicksone');
    expect(t.sent.single.url.path, '/api/v1/auth/firebase/session');
    expect(t.identity.calls, ['signIn']);
  });

  test('A refused Firebase session signs out of Firebase', () async {
    final t = build(
      (_) => http.Response(jsonEncode({'detail': 'not linked'}), 403),
    );
    await expectLater(
      t.repo.signIn('new@example.com', 'Pass!2345'),
      throwsA(isA<ApiException>()),
    );
    expect(t.identity.calls, ['signIn', 'signOut']);
  });

  test('Seeded accounts sign in with FastAPI only', () async {
    final t = build(
      (_) => http.Response(
        jsonEncode({'access_token': 'legacy', 'user': _user}),
        200,
      ),
    );
    t.identity.signInErrors.add(
      FirebaseAuthException(code: 'invalid-credential'),
    );
    final session = await t.repo.signIn('demo@clicksone.dev', 'Clicksone!123');
    expect(session.accessToken, 'legacy');
    expect(t.sent.single.url.path, '/api/v1/auth/login');
    expect(t.identity.calls, ['signIn']);
  });

  test('First sign-in after verifying signs in to Firebase once FastAPI '
      'has moved the account', () async {
    final t = build(
      (_) => http.Response(
        jsonEncode({'access_token': 'moved', 'user': _user, 'firebase': true}),
        200,
      ),
    );
    t.identity.signInErrors.add(FirebaseAuthException(code: 'user-not-found'));
    final session = await t.repo.signIn('new@example.com', 'Pass!2345');
    expect(session.accessToken, 'moved');
    expect(t.sent.single.url.path, '/api/v1/auth/login');
    expect(t.identity.calls, ['signIn', 'signIn']);
  });

  test('If Firebase sign-in fails after the move, the session still '
      'works', () async {
    final t = build(
      (_) => http.Response(
        jsonEncode({'access_token': 'moved', 'user': _user, 'firebase': true}),
        200,
      ),
    );
    t.identity.signInErrors.addAll([
      FirebaseAuthException(code: 'user-not-found'),
      FirebaseAuthException(code: 'network-request-failed'),
    ]);
    final session = await t.repo.signIn('new@example.com', 'Pass!2345');
    expect(session.accessToken, 'moved');
    expect(t.identity.calls, ['signIn', 'signIn', 'signOut']);
  });

  test('An unverified account surfaces 403 so the app opens Verify', () async {
    final t = build(
      (_) => http.Response(jsonEncode({'detail': 'verify'}), 403),
    );
    t.identity.signInErrors.add(FirebaseAuthException(code: 'user-not-found'));
    await expectLater(
      t.repo.signIn('new@example.com', 'Pass!2345'),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 403)),
    );
  });

  test('Firebase sign-in errors read clearly', () async {
    final t = build((_) => http.Response('{}', 500));
    t.identity.signInErrors.add(
      FirebaseAuthException(code: 'too-many-requests'),
    );
    await expectLater(
      t.repo.signIn('new@example.com', 'Pass!2345'),
      throwsA(
        isA<ApiException>().having(
          (e) => e.message,
          'message',
          'Too many attempts. Please wait a moment and try again.',
        ),
      ),
    );
    expect(t.sent, isEmpty);
  });

  test('Reset asks FastAPI and Firebase; a Firebase miss reads the '
      'same', () async {
    final t = build((_) => http.Response(jsonEncode({'message': 'ok'}), 200));
    t.identity.resetError = FirebaseAuthException(code: 'user-not-found');
    await t.repo.requestPasswordReset('demo@clicksone.dev');
    expect(t.sent.single.url.path, '/api/v1/auth/password-reset/request');
    expect(t.identity.calls, ['reset']);
  });
}
