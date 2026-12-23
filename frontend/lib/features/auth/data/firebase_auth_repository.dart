import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../firebase_options.dart';

import '../../../core/api/api_client.dart';
import '../../../core/firebase/cloud_account.dart';
import '../models/auth_session.dart';
import 'auth_repository.dart';

/// A Firebase account as the app needs it.
class FirebaseAccount {
  const FirebaseAccount({
    required this.uid,
    required this.email,
    required this.name,
    required this.verified,
  });

  final String uid;
  final String email;
  final String name;
  final bool verified;
}

/// The Firebase Authentication calls the app makes. Behind an interface so
/// tests run without the Firebase plugins.
abstract interface class FirebaseIdentityClient {
  Future<FirebaseAccount> signIn(String email, String password);

  /// Opens Google's sign-in. Throws [GoogleSignInCanceled] when the person
  /// closes Google's sheet.
  Future<FirebaseAccount> signInWithGoogle();

  /// Creates the account, sets its name and emails a verification link. The
  /// new account stays signed in to Firebase (not to the app) so the app can
  /// check later whether the link was opened.
  Future<FirebaseAccount> createAccount(
    String name,
    String email,
    String password,
  );

  /// Emails the signed-in (unverified) account a new verification link.
  Future<void> sendVerificationEmail();

  /// Asks Firebase again whether the signed-in account opened its link.
  Future<bool> reloadVerified();

  /// The email of the account signed in to Firebase, if any.
  String? get currentEmail;

  /// The account signed in to Firebase, if any.
  FirebaseAccount? get currentAccount;

  Future<void> sendPasswordReset(String email);

  Future<void> signOut();

  /// Deletes the signed-in account and its data. Throws [PasswordNeeded]
  /// when Firebase wants a fresh sign-in and no [password] was given.
  Future<void> deleteAccount({String? password});

  /// Removes the signed-in account if its email is still unverified, so
  /// the address is free for a new Sign Up. Signs out either way.
  Future<void> deleteUnverified();
}

class FirebaseAuthIdentityClient implements FirebaseIdentityClient {
  FirebaseAuthIdentityClient([FirebaseAuth? auth])
    : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  static FirebaseAccount _account(User user) => FirebaseAccount(
    uid: user.uid,
    email: user.email ?? '',
    name: (user.displayName?.trim().isNotEmpty ?? false)
        ? user.displayName!.trim()
        : (user.email ?? '').split('@').first,
    verified: user.emailVerified,
  );

  @override
  Future<FirebaseAccount> signIn(String email, String password) async {
    final result = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    return _account(result.user!);
  }

  static Future<void>? _googleReady;

  /// Google sign-in settings from the Firebase project "clicksone":
  /// iOS uses its own client; Android asks for an ID token for the web
  /// client (client_type 3 in android/app/google-services.json).
  static Future<void> _initGoogle() =>
      _googleReady ??= GoogleSignIn.instance.initialize(
        clientId: defaultTargetPlatform == TargetPlatform.iOS
            ? DefaultFirebaseOptions.ios.iosClientId
            : null,
        serverClientId: defaultTargetPlatform == TargetPlatform.android
            ? googleWebClientId
            : null,
      );

  static Future<AuthCredential> _googleCredential() async {
    await _initGoogle();
    final GoogleSignInAccount account;
    try {
      account = await GoogleSignIn.instance.authenticate();
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) {
        throw const GoogleSignInCanceled();
      }
      rethrow;
    }
    return GoogleAuthProvider.credential(
      idToken: account.authentication.idToken,
    );
  }

  @override
  Future<FirebaseAccount> signInWithGoogle() async {
    final result = await _auth.signInWithCredential(await _googleCredential());
    return _account(result.user!);
  }

  @override
  Future<FirebaseAccount> createAccount(
    String name,
    String email,
    String password,
  ) async {
    final result = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    final user = result.user!;
    await user.updateDisplayName(name);
    await user.sendEmailVerification();
    return FirebaseAccount(
      uid: user.uid,
      email: user.email ?? email,
      name: name,
      verified: false,
    );
  }

  @override
  Future<void> sendVerificationEmail() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw const ApiException('Please sign in again to get a new link.');
    }
    await user.sendEmailVerification();
  }

  @override
  Future<bool> reloadVerified() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    await user.reload();
    return _auth.currentUser?.emailVerified ?? false;
  }

  @override
  String? get currentEmail => _auth.currentUser?.email;

  @override
  FirebaseAccount? get currentAccount {
    final user = _auth.currentUser;
    return user == null ? null : _account(user);
  }

  @override
  Future<void> sendPasswordReset(String email) =>
      _auth.sendPasswordResetEmail(email: email);

  @override
  Future<void> signOut() async {
    await _auth.signOut();
    // Also forget the Google account, so the next tap lets the person pick.
    if (_googleReady != null) await GoogleSignIn.instance.signOut();
  }

  @override
  Future<void> deleteAccount({String? password}) async {
    final user = _auth.currentUser;
    if (user == null) throw const ApiException('Please sign in again.');
    final email = user.email ?? '';
    final usesGoogle = user.providerData.any(
      (info) => info.providerId == 'google.com',
    );
    // Firebase only deletes an account that signed in a few minutes ago.
    if (password != null) {
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: email, password: password),
      );
    } else if (!await _signedInRecently(user)) {
      if (!usesGoogle) throw const PasswordNeeded();
      await user.reauthenticateWithCredential(await _googleCredential());
    }
    // Data first (the rules need the signed-in account), then the account.
    await deleteCloudData(FirebaseFirestore.instance, user.uid);
    await user.delete();
    if (_googleReady != null) await GoogleSignIn.instance.signOut();
  }

  @override
  Future<void> deleteUnverified() async {
    final user = _auth.currentUser;
    if (user == null) return;
    try {
      await user.reload();
      final current = _auth.currentUser;
      // Nothing is stored for an unverified account, only the login.
      if (current != null && !current.emailVerified) await current.delete();
    } on FirebaseAuthException {
      // e.g. requires-recent-login: Sign Up frees it with the password.
    }
    await _auth.signOut();
  }

  static Future<bool> _signedInRecently(User user) async {
    final at = (await user.getIdTokenResult()).authTime;
    return at != null &&
        DateTime.now().difference(at) < const Duration(minutes: 4);
  }
}

/// The web OAuth client of the Firebase project "clicksone" (not a secret;
/// it is in google-services.json). Android needs it to get an ID token.
const googleWebClientId =
    '24875863985-gujuqd109epk5u6gm449qjtkiujj6qdc.apps.googleusercontent.com';

/// The person closed Google's sign-in sheet; nothing to report.
class GoogleSignInCanceled implements Exception {
  const GoogleSignInCanceled();
}

/// Accounts live entirely in Firebase, so the app works on any phone with no
/// server of our own:
///
/// * Sign Up creates the Firebase account and Firebase emails a link to
///   verify the address. Sign In works once the link was opened.
/// * Sign In and Google give a session for the Firebase account; chats,
///   orders and notifications use Firestore with it.
/// * Forgot / Change Password: Firebase emails a link to choose a new one.
/// * Delete Account removes the Firestore data and the Firebase account.
class FirebaseAuthRepository implements AuthRepository, VerifiesByLink {
  FirebaseAuthRepository({required this.identity});

  final FirebaseIdentityClient identity;

  /// The session token for a Firebase account: "firebase:<uid>".
  static const tokenPrefix = 'firebase:';

  static AuthSession _session(FirebaseAccount account) => AuthSession(
    accessToken: '$tokenPrefix${account.uid}',
    user: AuthUser(id: 0, email: account.email, name: account.name),
    firebase: true,
  );

  /// A discard still running (Verify was just left); Sign Up waits for it.
  static Future<void>? _discarding;

  /// An email is only kept once it is verified: an unverified sign-up for
  /// the same address is replaced by this one.
  @override
  Future<SignUpResult> signUp(
    String name,
    String email,
    String password,
  ) async {
    await _discarding;
    try {
      FirebaseAccount account;
      try {
        account = await identity.createAccount(name, email, password);
      } on FirebaseAuthException catch (error) {
        if (error.code != 'email-already-in-use') rethrow;
        await _freeUnverified(email, password);
        account = await identity.createAccount(name, email, password);
      }
      return SignUpResult(
        user: AuthUser(id: 0, email: account.email, name: name),
        message: 'We sent a verification link to ${account.email}.',
      );
    } on FirebaseAuthException catch (error) {
      throw ApiException(_message(error));
    }
  }

  /// The address already has an account. Unverified with this password:
  /// remove it so Sign Up can start again. Otherwise explain what to do.
  Future<void> _freeUnverified(String email, String password) async {
    final FirebaseAccount existing;
    try {
      existing = await identity.signIn(email, password);
    } on FirebaseAuthException {
      throw const ApiException(
        'This email is already registered. Sign in, or use Forgot '
        'password if it is yours.',
      );
    }
    if (existing.verified) {
      await identity.signOut();
      throw const ApiException(
        'An account with this email already exists. Please sign in.',
      );
    }
    await identity.deleteUnverified();
  }

  /// Leaving Verify without opening the link cancels the sign-up: the
  /// unverified account is removed so the email can be used again.
  @override
  Future<void> discardUnverified() =>
      _discarding = identity.deleteUnverified().catchError((Object _) {});

  @override
  Future<AuthSession> signIn(String email, String password) async {
    final FirebaseAccount account;
    try {
      account = await identity.signIn(email, password);
    } on FirebaseAuthException catch (error) {
      throw ApiException(_message(error));
    }
    if (!account.verified) {
      // Stays signed in to Firebase so Verify can check and resend.
      throw const ApiException(
        'Please verify your email first.',
        statusCode: 403,
      );
    }
    return _session(account);
  }

  @override
  Future<AuthSession> signInWithGoogle() async {
    try {
      return _session(await identity.signInWithGoogle());
    } on FirebaseAuthException catch (error) {
      throw ApiException(_message(error));
    }
  }

  /// Checks whether the verification link was opened (the code is unused:
  /// Firebase verifies by link).
  @override
  Future<String> verifyEmail(String email, String code) async {
    if (identity.currentEmail?.toLowerCase() != email.toLowerCase()) {
      throw const ApiException(
        'Please sign in with this email, then verify it.',
      );
    }
    final verified = await identity.reloadVerified();
    if (!verified) {
      throw ApiException(
        'Your email is not verified yet. Open the link we sent to $email '
        '(check spam too), then tap I have verified.',
      );
    }
    // The app session starts at Sign In, with the password.
    await identity.signOut();
    return 'Email verified. You can now sign in.';
  }

  /// Checks Firebase quietly; once the link was opened, signs the person
  /// straight in (no need to type the password again).
  @override
  Future<AuthSession?> sessionIfVerified() async {
    if (!await identity.reloadVerified()) return null;
    final account = identity.currentAccount;
    return account == null ? null : _session(account);
  }

  @override
  Future<String> resendVerificationCode(String email) async {
    try {
      await identity.sendVerificationEmail();
    } on FirebaseAuthException catch (error) {
      throw ApiException(_message(error));
    }
    return 'A new link has been sent to $email.';
  }

  @override
  Future<void> requestPasswordReset(String email) async {
    try {
      await identity.sendPasswordReset(email);
    } on FirebaseAuthException catch (error) {
      // Don't reveal whether an account exists.
      if (error.code == 'user-not-found') return;
      throw ApiException(_message(error));
    }
  }

  /// Firebase's reset link opens its own page to choose the new password.
  @override
  Future<void> confirmPasswordReset(String token, String password) async =>
      throw const ApiException(
        'Open the link in your email to choose a new password.',
      );

  /// Deletes the account everywhere. Throws [PasswordNeeded] when Firebase
  /// wants the password again first.
  Future<void> deleteAccount({String? password}) async {
    try {
      await identity.deleteAccount(password: password);
    } on FirebaseAuthException catch (error) {
      throw ApiException(_message(error));
    }
  }

  static String _message(FirebaseAuthException error) => switch (error.code) {
    'user-not-found' ||
    'wrong-password' ||
    'invalid-credential' ||
    'invalid-login-credentials' ||
    'INVALID_LOGIN_CREDENTIALS' => 'Email or password is incorrect.',
    'email-already-in-use' =>
      'An account with this email already exists. Please sign in.',
    'invalid-email' => 'Enter a valid email address.',
    'weak-password' => 'Choose a stronger password.',
    'too-many-requests' =>
      'Too many attempts. Please wait a moment and try again.',
    'user-disabled' => 'This account has been disabled.',
    'requires-recent-login' => 'Please enter your password again.',
    'network-request-failed' =>
      'No internet connection. Please check it and try again.',
    'account-exists-with-different-credential' =>
      'This email already has an account. Sign in with your password.',
    _ => 'Something went wrong. Please try again.',
  };
}
