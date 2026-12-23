import 'package:clicksone_app/core/api/api_client.dart';
import 'package:clicksone_app/core/firebase/cloud_account.dart';
import 'package:clicksone_app/features/auth/data/auth_repository.dart';
import 'package:clicksone_app/features/auth/data/firebase_auth_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';

/// Firebase Authentication in memory: accounts by email.
class FakeIdentity implements FirebaseIdentityClient {
  final accounts = <String, ({String password, String name, bool verified})>{};
  final calls = <String>[];
  String? signedIn;
  bool needsPassword = false;

  FirebaseAccount _account(String email) => FirebaseAccount(
    uid: 'uid-$email',
    email: email,
    name: accounts[email]!.name,
    verified: accounts[email]!.verified,
  );

  @override
  Future<FirebaseAccount> createAccount(
    String name,
    String email,
    String password,
  ) async {
    calls.add('create');
    if (accounts.containsKey(email)) {
      throw FirebaseAuthException(code: 'email-already-in-use');
    }
    accounts[email] = (password: password, name: name, verified: false);
    signedIn = email;
    calls.add('sendVerification');
    return _account(email);
  }

  @override
  Future<FirebaseAccount> signIn(String email, String password) async {
    calls.add('signIn');
    final account = accounts[email];
    if (account == null || account.password != password) {
      throw FirebaseAuthException(code: 'invalid-credential');
    }
    signedIn = email;
    return _account(email);
  }

  @override
  Future<FirebaseAccount> signInWithGoogle() async {
    calls.add('google');
    accounts.putIfAbsent(
      'g@example.com',
      () => (password: '', name: 'Google User', verified: true),
    );
    signedIn = 'g@example.com';
    return _account('g@example.com');
  }

  void openLink(String email) {
    final a = accounts[email]!;
    accounts[email] = (password: a.password, name: a.name, verified: true);
  }

  @override
  Future<bool> reloadVerified() async => accounts[signedIn]?.verified ?? false;

  @override
  String? get currentEmail => signedIn;

  @override
  FirebaseAccount? get currentAccount =>
      signedIn == null ? null : _account(signedIn!);

  @override
  Future<void> sendVerificationEmail() async => calls.add('sendVerification');

  @override
  Future<void> sendPasswordReset(String email) async {
    calls.add('reset:$email');
    if (!accounts.containsKey(email)) {
      throw FirebaseAuthException(code: 'user-not-found');
    }
  }

  @override
  Future<void> signOut() async {
    calls.add('signOut');
    signedIn = null;
  }

  @override
  Future<void> deleteAccount({String? password}) async {
    if (needsPassword && password == null) throw const PasswordNeeded();
    if (password != null && accounts[signedIn]?.password != password) {
      throw FirebaseAuthException(code: 'wrong-password');
    }
    accounts.remove(signedIn);
    signedIn = null;
  }

  @override
  Future<void> deleteUnverified() async {
    calls.add('deleteUnverified');
    final email = signedIn;
    if (email != null && accounts[email]?.verified == false) {
      accounts.remove(email);
    }
    signedIn = null;
  }
}

void main() {
  late FakeIdentity identity;
  late FirebaseAuthRepository repo;

  setUp(() {
    identity = FakeIdentity();
    repo = FirebaseAuthRepository(identity: identity);
  });

  test('Everything goes to Firebase: no server is needed', () {
    expect(repo, isA<VerifiesByLink>());
  });

  test('Sign Up creates the Firebase account and emails a link', () async {
    final result = await repo.signUp('New', 'new@example.com', 'Pass!2345');
    expect(result.user.email, 'new@example.com');
    expect(result.message, contains('verification link'));
    expect(identity.calls, ['create', 'sendVerification']);
  });

  test('Sign In waits for the link, then gives a Firebase session', () async {
    await repo.signUp('New', 'new@example.com', 'Pass!2345');

    // Not verified yet: 403 makes the app open Verify.
    await expectLater(
      repo.signIn('new@example.com', 'Pass!2345'),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 403)),
    );
    await expectLater(
      repo.verifyEmail('new@example.com', ''),
      throwsA(isA<ApiException>()),
    );

    identity.openLink('new@example.com');
    expect(
      await repo.verifyEmail('new@example.com', ''),
      contains('You can now sign in'),
    );

    final session = await repo.signIn('new@example.com', 'Pass!2345');
    expect(session.firebase, isTrue);
    expect(session.accessToken, 'firebase:uid-new@example.com');
    expect(session.user.name, 'New');
  });

  test('Wrong passwords and taken emails read clearly', () async {
    await repo.signUp('New', 'new@example.com', 'Pass!2345');
    await expectLater(
      repo.signIn('new@example.com', 'nope'),
      throwsA(
        isA<ApiException>().having(
          (e) => e.message,
          'message',
          'Email or password is incorrect.',
        ),
      ),
    );
    identity.openLink('new@example.com');
    await expectLater(
      repo.signUp('Again', 'new@example.com', 'Pass!2345'),
      throwsA(
        isA<ApiException>().having(
          (e) => e.message,
          'message',
          contains('already exists'),
        ),
      ),
    );
  });

  test(
    'An unverified email is not kept: signing up again with it works',
    () async {
      await repo.signUp('Typo', 'fake@example.com', 'Pass!2345');
      expect(identity.accounts['fake@example.com']?.verified, isFalse);

      // Same password: the old unverified sign-up is replaced.
      final again = await repo.signUp('Real', 'fake@example.com', 'Pass!2345');
      expect(again.user.name, 'Real');
      expect(identity.accounts['fake@example.com']?.name, 'Real');
      expect(identity.calls, contains('deleteUnverified'));
    },
  );

  test('Leaving Verify cancels the sign-up and frees the email', () async {
    await repo.signUp('Typo', 'fake@example.com', 'Pass!2345');
    await repo.discardUnverified();
    expect(identity.accounts.containsKey('fake@example.com'), isFalse);

    // Any password works now, as for a new email.
    await repo.signUp('Real', 'fake@example.com', 'Other!2345');
    expect(identity.accounts['fake@example.com']?.password, 'Other!2345');
  });

  test('A verified account is never removed by discard or sign up', () async {
    await repo.signUp('New', 'new@example.com', 'Pass!2345');
    identity.openLink('new@example.com');
    await repo.discardUnverified();
    expect(identity.accounts.containsKey('new@example.com'), isTrue);

    await expectLater(
      repo.signUp('Other', 'new@example.com', 'Wrong!2345'),
      throwsA(
        isA<ApiException>().having(
          (e) => e.message,
          'message',
          contains('Forgot password'),
        ),
      ),
    );
    expect(identity.accounts['new@example.com']?.name, 'New');
  });

  test('Google sign-in gives a Firebase session', () async {
    final session = await repo.signInWithGoogle();
    expect(session.accessToken, 'firebase:uid-g@example.com');
  });

  test('Forgot Password is sent by Firebase and never says who has an '
      'account', () async {
    await repo.requestPasswordReset('nobody@example.com');
    expect(identity.calls, ['reset:nobody@example.com']);
  });

  test('Delete Account asks for the password when Firebase needs it, then '
      'the same email can sign up again', () async {
    await repo.signUp('New', 'new@example.com', 'Pass!2345');
    identity.openLink('new@example.com');
    await repo.signIn('new@example.com', 'Pass!2345');

    identity.needsPassword = true;
    await expectLater(repo.deleteAccount(), throwsA(isA<PasswordNeeded>()));
    await expectLater(
      repo.deleteAccount(password: 'wrong'),
      throwsA(isA<ApiException>()),
    );
    await repo.deleteAccount(password: 'Pass!2345');
    expect(identity.accounts, isEmpty);

    final again = await repo.signUp('Back', 'new@example.com', 'New!23456');
    expect(again.user.email, 'new@example.com');
  });

  test('Deleting removes only that client\'s data from Firestore', () async {
    final db = FakeFirebaseFirestore();
    await db.collection('users').doc('u1').set({'name': 'Ali'});
    await db
        .collection('users')
        .doc('u1')
        .collection('notifications')
        .doc('n1')
        .set({'title': 'Hi'});
    await db.collection('orders').doc('o1').set({'userId': 'u1'});
    await db.collection('orders').doc('o2').set({'userId': 'u2'});
    final chat = db.collection('conversations').doc('c1');
    await chat.set({'userId': 'u1'});
    await chat.collection('messages').doc('m1').set({
      'text': 'Photo',
      'attachment': {'id': 'a1', 'parts': 2},
    });
    await chat
        .collection('attachments')
        .doc('a1')
        .collection('parts')
        .doc('0')
        .set({'senderId': 'u1'});
    await chat
        .collection('attachments')
        .doc('a1')
        .collection('parts')
        .doc('1')
        .set({'senderId': 'u1'});
    await db.collection('conversations').doc('c2').set({'userId': 'u2'});

    await deleteCloudData(db, 'u1');

    expect((await db.collection('users').doc('u1').get()).exists, isFalse);
    expect((await db.collection('users/u1/notifications').get()).docs, isEmpty);
    expect((await db.collection('orders').get()).docs.single.id, 'o2');
    expect((await db.collection('conversations').get()).docs.single.id, 'c2');
    expect((await chat.collection('messages').get()).docs, isEmpty);
    expect((await chat.collection('attachments/a1/parts').get()).docs, isEmpty);
  });

  test('Once the link is opened, the app signs straight in', () async {
    await repo.signUp('New', 'new@example.com', 'Pass!2345');
    expect(await repo.sessionIfVerified(), isNull);
    identity.openLink('new@example.com');
    final session = await repo.sessionIfVerified();
    expect(session?.accessToken, 'firebase:uid-new@example.com');
  });
}
