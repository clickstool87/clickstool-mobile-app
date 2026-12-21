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

/// Thrown when an invited person signs in before verifying their email.
class VerifyEmailFirst implements Exception {
  const VerifyEmailFirst(this.email);

  final String email;

  @override
  String toString() =>
      'Please verify your email first. We sent a link to $email: open it, '
      'then sign in again.';
}

/// Signs CSRs in. Only accounts with an active `team/{uid}` document get
/// in; everyone else is signed straight out again. Someone an admin invited
/// by email gets that access the first time they sign in.
abstract class CsrAuth {
  Future<CsrMember?> current();
  Future<CsrMember> signIn(String email, String password);
  Future<void> signOut();

  /// For an invited CSR without an account: creates it and emails a link to
  /// verify the address. Returns a message to show.
  Future<String> setUpAccount(String email, String password);

  /// Emails a link to choose a new password.
  Future<void> resetPassword(String email);

  /// If the dashboard was opened from an invite email's link: signs the
  /// person in, turns their invite into access and returns them. Null when
  /// the address is not an invite link.
  Future<CsrMember?> completeInviteLink(Uri link);

  /// Sets the signed-in person's password (after joining from an invite).
  Future<void> choosePassword(String password);
}

class FirebaseCsrAuth implements CsrAuth {
  FirebaseCsrAuth(this.auth, this.db);

  final FirebaseAuth auth;
  final FirebaseFirestore db;

  Future<CsrMember> _member(User user, {bool claim = false}) async {
    var doc = await db.collection('team').doc(user.uid).get();
    if (!doc.exists && claim) {
      await _acceptInvite(user);
      doc = await db.collection('team').doc(user.uid).get();
    }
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

  /// Turns an admin's invite for this email into dashboard access.
  Future<void> _acceptInvite(User user) async {
    final email = user.email?.trim().toLowerCase();
    if (email == null || email.isEmpty) return;
    if (!user.emailVerified) {
      await user.reload();
    }
    final fresh = auth.currentUser ?? user;
    if (!fresh.emailVerified) {
      // Only a verified email can accept an invite.
      try {
        await fresh.sendEmailVerification();
      } on FirebaseAuthException {
        // Sent recently already.
      }
      await auth.signOut();
      throw VerifyEmailFirst(email);
    }
    // The sign-in token must carry "email verified" for the rules.
    await fresh.getIdToken(true);
    final DocumentSnapshot<Map<String, dynamic>> invite;
    try {
      invite = await db.collection('teamInvites').doc(email).get();
    } on FirebaseException {
      return;
    }
    final data = invite.data();
    if (!invite.exists || data == null || data['active'] != true) return;
    final batch = db.batch()
      ..set(db.collection('team').doc(fresh.uid), {
        'email': email,
        'name': (data['name'] as String?)?.trim().isNotEmpty == true
            ? data['name']
            : email.split('@').first,
        'role': data['role'] == 'admin' ? 'admin' : 'csr',
        'active': true,
        'invitedBy': data['invitedBy'] ?? '',
        'updatedAt': FieldValue.serverTimestamp(),
      })
      ..delete(invite.reference);
    await batch.commit();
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
    return _member(credential.user!, claim: true);
  }

  @override
  Future<void> signOut() => auth.signOut();

  @override
  Future<String> setUpAccount(String email, String password) async {
    final credential = await auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    await credential.user!.sendEmailVerification();
    await auth.signOut();
    return 'Account created. We sent a link to ${email.trim()}: open it to '
        'verify your email, then sign in here.';
  }

  @override
  Future<void> resetPassword(String email) =>
      auth.sendPasswordResetEmail(email: email.trim());

  @override
  Future<CsrMember?> completeInviteLink(Uri link) async {
    final url = link.toString();
    final email = link.queryParameters['invite'];
    if (email == null || email.isEmpty || !auth.isSignInWithEmailLink(url)) {
      return null;
    }
    final credential = await auth.signInWithEmailLink(
      email: email,
      emailLink: url,
    );
    return _member(credential.user!, claim: true);
  }

  @override
  Future<void> choosePassword(String password) =>
      auth.currentUser!.updatePassword(password);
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
    role: 'admin',
  );

  @override
  Future<void> signOut() async {}

  @override
  Future<String> setUpAccount(String email, String password) async =>
      'Demo: no account is created.';

  @override
  Future<void> resetPassword(String email) async {}

  @override
  Future<CsrMember?> completeInviteLink(Uri link) async => null;

  @override
  Future<void> choosePassword(String password) async {}
}

/// Friendly text for a sign-in failure.
String csrSignInError(Object error) {
  if (error is NotTeamMember || error is VerifyEmailFirst) {
    return error.toString();
  }
  if (error is FirebaseAuthException) {
    return switch (error.code) {
      'invalid-credential' ||
      'wrong-password' ||
      'user-not-found' ||
      'invalid-email' => 'Email or password is not right.',
      'too-many-requests' => 'Too many tries. Please wait a minute.',
      'network-request-failed' => 'No internet connection.',
      'email-already-in-use' =>
        'This email already has an account. Sign in with it, or use '
            'Forgot password.',
      'weak-password' => 'Choose a stronger password (8+ characters).',
      'invalid-action-code' || 'expired-action-code' =>
        'This invite link was already used or has expired. Sign in, or ask '
            'your admin to send a new invite.',
      _ => 'Could not sign in. Please try again.',
    };
  }
  return 'Could not sign in. Please try again.';
}
