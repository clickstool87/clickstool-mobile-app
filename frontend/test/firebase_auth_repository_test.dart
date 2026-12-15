import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:clicksone_app/core/api/api_client.dart';
import 'package:clicksone_app/features/auth/data/firebase_auth_repository.dart';

class FakeIdentity implements FirebaseIdentityClient {
  final calls = <String>[];
  FirebaseAuthException? signInError;
  FirebaseAuthException? createError;

  @override
  Future<String> createAccount(String email, String password) async {
    calls.add('create');
    if (createError != null) throw createError!;
    return 'firebase-id-token-create';
  }

  @override
  Future<String> signIn(String email, String password) async {
    calls.add('signIn');
    if (signInError != null) throw signInError!;
    return 'firebase-id-token-signin';
  }

  @override
  Future<String> signInWithGoogle() async {
    calls.add('google');
    return 'firebase-id-token-google';
  }

  @override
  Future<void> deleteCurrentAccount() async => calls.add('delete');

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
  test(
    'Sign Up sends the Firebase ID token to FastAPI, then signs out',
    () async {
      final t = build(
        (_) => http.Response(
          jsonEncode({'message': 'ok', 'user': _user, 'code_sent': true}),
          201,
        ),
      );
      final result = await t.repo.signUp('New', 'new@example.com', 'Pass!2345');
      expect(result.user.email, 'new@example.com');
      final body = jsonDecode(t.sent.single.body) as Map<String, dynamic>;
      expect(body['firebase_id_token'], 'firebase-id-token-create');
      expect(t.identity.calls, ['create', 'signOut']);
    },
  );

  test('A refused Sign Up deletes the new Firebase account', () async {
    final t = build(
      (_) => http.Response(jsonEncode({'detail': 'exists'}), 409),
    );
    await expectLater(
      t.repo.signUp('New', 'new@example.com', 'Pass!2345'),
      throwsA(isA<ApiException>()),
    );
    expect(t.identity.calls, ['create', 'delete', 'signOut']);
  });

  test('Google sign-in is swapped for a Clicksone session', () async {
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
    expect(t.identity.calls, ['google', 'signOut']);
  });

  test('A refused Google sign-in still signs out of Firebase', () async {
    final t = build(
      (_) => http.Response(jsonEncode({'detail': 'exists'}), 409),
    );
    await expectLater(t.repo.signInWithGoogle(), throwsA(isA<ApiException>()));
    expect(t.identity.calls, ['google', 'signOut']);
  });

  test('Firebase Sign In is swapped for a Clicksone session', () async {
    final t = build(
      (_) => http.Response(
        jsonEncode({'access_token': 'clicksone', 'user': _user}),
        200,
      ),
    );
    final session = await t.repo.signIn('new@example.com', 'Pass!2345');
    expect(session.accessToken, 'clicksone');
    expect(t.sent.single.url.path, '/api/v1/auth/firebase/session');
    expect(t.identity.calls, ['signIn', 'signOut']);
  });

  test('Accounts not in Firebase fall back to the FastAPI password', () async {
    final t = build(
      (_) => http.Response(
        jsonEncode({'access_token': 'legacy', 'user': _user}),
        200,
      ),
    );
    t.identity.signInError = FirebaseAuthException(code: 'invalid-credential');
    final session = await t.repo.signIn('demo@clicksone.dev', 'Clicksone!123');
    expect(session.accessToken, 'legacy');
    expect(t.sent.single.url.path, '/api/v1/auth/login');
  });

  test('An unverified account surfaces 403 so the app opens Verify', () async {
    final t = build(
      (_) => http.Response(jsonEncode({'detail': 'verify'}), 403),
    );
    await expectLater(
      t.repo.signIn('new@example.com', 'Pass!2345'),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 403)),
    );
  });

  test('Firebase sign-up errors read clearly', () async {
    final t = build((_) => http.Response('{}', 500));
    t.identity.createError = FirebaseAuthException(
      code: 'email-already-in-use',
    );
    await expectLater(
      t.repo.signUp('New', 'new@example.com', 'Pass!2345'),
      throwsA(
        isA<ApiException>().having(
          (e) => e.message,
          'message',
          'An account with this email already exists.',
        ),
      ),
    );
    expect(t.sent, isEmpty);
  });
}
