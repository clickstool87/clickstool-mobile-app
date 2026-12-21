import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'csr_models.dart';

/// Thrown when the email and password are right but the person is not on
/// the Clicksone team.
class NotTeamMember implements Exception {
  const NotTeamMember();

  @override
  String toString() =>
      'This account does not have CSR access. Ask an admin to turn it on.';
}

/// Signs CSRs in. Only accounts with a `team/{uid}` document (turned on in
/// Firebase) get in; everyone else is signed straight out again.
abstract class CsrAuth {
  Future<CsrMember?> current();
  Future<CsrMember> signIn(String email, String password);
  Future<void> signOut();
}

class FirebaseCsrAuth implements CsrAuth {
  FirebaseCsrAuth(this.auth, this.db);

  final FirebaseAuth auth;
  final FirebaseFirestore db;

  Future<CsrMember> _member(User user) async {
    final doc = await db.collection('team').doc(user.uid).get();
    final data = doc.data();
    if (!doc.exists || data == null || data['active'] == false) {
      await auth.signOut();
      throw const NotTeamMember();
    }
    final email = user.email ?? '';
    return CsrMember(
      uid: user.uid,
      email: email,
      name: (data['name'] as String?)?.trim().isNotEmpty == true
          ? data['name'] as String
          : email.split('@').first,
      role: data['role'] as String? ?? 'csr',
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
  Future<CsrMember> signIn(String email, String password) async {
    final credential = await auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    return _member(credential.user!);
  }

  @override
  Future<void> signOut() => auth.signOut();
}

/// For the labelled demo: anyone gets in as a sample CSR.
class DemoCsrAuth implements CsrAuth {
  @override
  Future<CsrMember?> current() async => null;

  @override
  Future<CsrMember> signIn(String email, String password) async => CsrMember(
    uid: 'demo-csr',
    email: email.trim().isEmpty ? 'csr@demo' : email.trim(),
    name: 'Demo CSR',
  );

  @override
  Future<void> signOut() async {}
}

/// Friendly text for a sign-in failure.
String csrSignInError(Object error) {
  if (error is NotTeamMember) return error.toString();
  if (error is FirebaseAuthException) {
    return switch (error.code) {
      'invalid-credential' ||
      'wrong-password' ||
      'user-not-found' ||
      'invalid-email' => 'Email or password is not right.',
      'too-many-requests' => 'Too many tries. Please wait a minute.',
      'network-request-failed' => 'No internet connection.',
      _ => 'Could not sign in. Please try again.',
    };
  }
  return 'Could not sign in. Please try again.';
}
