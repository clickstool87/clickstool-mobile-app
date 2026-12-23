import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'csr_models.dart';

/// Thrown when the email and password are right but the person is not on
/// the Clicksone team.
class NotTeamMember implements Exception {
  const NotTeamMember();

  @override
  String toString() =>
      'Only the Clicksone Gmail can open the dashboard. Sign in with that '
      'account.';
}

/// The one Clicksone account that signs in to the dashboard. Every CSR
/// uses it (the Clicksone admin Gmail).
const csrAccountEmail = 'clickstool87@gmail.com';

/// Signs the team in with the one Clicksone Gmail account: with Google, or
/// with a sign-in link emailed to it. The browser stays signed in, so the
/// dashboard opens straight away next time. Only the admin account in
/// `team/{uid}` gets in; anyone else is signed straight out again.
abstract class CsrAuth {
  Future<CsrMember?> current();

  /// Signs in with Google (pick the Clicksone Gmail).
  Future<CsrMember> signInWithGoogle();

  /// Emails a sign-in link to the Clicksone Gmail.
  Future<void> sendSignInLink();

  /// If the dashboard was opened from the emailed link: signs in and
  /// returns the member. Null when the address is not such a link.
  Future<CsrMember?> completeSignInLink(Uri link);

  Future<void> signOut();
}

class FirebaseCsrAuth implements CsrAuth {
  FirebaseCsrAuth(this.auth, this.db);

  final FirebaseAuth auth;
  final FirebaseFirestore db;

  Future<CsrMember> _member(User user) async {
    final doc = await db.collection('team').doc(user.uid).get();
    final data = doc.data();
    if (!doc.exists ||
        data == null ||
        data['active'] == false ||
        data['role'] != 'admin') {
      await auth.signOut();
      throw const NotTeamMember();
    }
    return CsrMember(
      uid: user.uid,
      email: user.email ?? '',
      name: 'Clicks Team',
      role: 'admin',
    );
  }

  @override
  Future<CsrMember?> current() async {
    final user = auth.currentUser ?? await auth.authStateChanges().first;
    if (user == null) return null;
    try {
      return await _member(user);
    } on Exception {
      return null;
    }
  }

  @override
  Future<CsrMember> signInWithGoogle() async {
    final provider = GoogleAuthProvider()
      ..setCustomParameters({
        'login_hint': csrAccountEmail,
        'prompt': 'select_account',
      });
    final credential = await auth.signInWithPopup(provider);
    return _member(credential.user!);
  }

  @override
  Future<void> sendSignInLink() {
    final here = Uri.base;
    final back = Uri(
      scheme: here.scheme,
      host: here.host,
      port: here.hasPort ? here.port : null,
      path: '/',
      queryParameters: {'signin': '1'},
    );
    return auth.sendSignInLinkToEmail(
      email: csrAccountEmail,
      actionCodeSettings: ActionCodeSettings(
        url: back.toString(),
        handleCodeInApp: true,
      ),
    );
  }

  @override
  Future<CsrMember?> completeSignInLink(Uri link) async {
    final url = link.toString();
    if (!auth.isSignInWithEmailLink(url)) return null;
    final credential = await auth.signInWithEmailLink(
      email: csrAccountEmail,
      emailLink: url,
    );
    return _member(credential.user!);
  }

  @override
  Future<void> signOut() => auth.signOut();
}

/// For the labelled demo: anyone gets in as a sample CSR.
class DemoCsrAuth implements CsrAuth {
  static const _member = CsrMember(
    uid: 'demo-csr',
    email: 'csr@demo',
    name: 'Clicks Team',
    role: 'admin',
  );

  @override
  Future<CsrMember?> current() async => null;

  @override
  Future<CsrMember> signInWithGoogle() async => _member;

  @override
  Future<void> sendSignInLink() async {}

  @override
  Future<CsrMember?> completeSignInLink(Uri link) async => null;

  @override
  Future<void> signOut() async {}
}

/// Friendly text for a sign-in failure.
String csrSignInError(Object error) {
  if (error is NotTeamMember) {
    return error.toString();
  }
  if (error is FirebaseAuthException) {
    return switch (error.code) {
      'popup-closed-by-user' ||
      'cancelled-popup-request' => 'Sign-in was closed. Please try again.',
      'popup-blocked' =>
        'The browser blocked the Google window. Allow pop-ups for this '
            'site, or use the email link instead.',
      'too-many-requests' => 'Too many tries. Please wait a minute.',
      'network-request-failed' => 'No internet connection.',
      'invalid-action-code' || 'expired-action-code' =>
        'This sign-in link was already used or has expired. Send a new one.',
      _ => 'Could not sign in. Please try again.',
    };
  }
  return 'Could not sign in. Please try again.';
}
