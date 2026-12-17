import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../firebase_options.dart';

import '../../../core/api/api_client.dart';
import '../models/auth_session.dart';
import 'auth_repository.dart';

/// The few Firebase Authentication calls the app needs. Behind an interface
/// so tests can run without the Firebase plugins.
abstract interface class FirebaseIdentityClient {
  /// Signs in and returns a fresh ID token.
  Future<String> signIn(String email, String password);

  /// Opens Google's sign-in, signs in to Firebase with that Google account
  /// and returns the Firebase ID token. Throws [GoogleSignInCanceled] when
  /// the person closes Google's sheet.
  Future<String> signInWithGoogle();

  /// Asks Firebase to email its password-reset link.
  Future<void> sendPasswordReset(String email);

  Future<void> signOut();
}

class FirebaseAuthIdentityClient implements FirebaseIdentityClient {
  FirebaseAuthIdentityClient([FirebaseAuth? auth])
    : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  @override
  Future<String> signIn(String email, String password) async {
    final result = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    // Forced refresh, so email_verified reflects the server-side update.
    return (await result.user!.getIdToken(true))!;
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

  @override
  Future<String> signInWithGoogle() async {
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
    final googleIdToken = account.authentication.idToken;
    final result = await _auth.signInWithCredential(
      GoogleAuthProvider.credential(idToken: googleIdToken),
    );
    return (await result.user!.getIdToken(true))!;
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
}

/// The web OAuth client of the Firebase project "clicksone" (not a secret;
/// it is in google-services.json). Android needs it to get an ID token.
const googleWebClientId =
    '24875863985-gujuqd109epk5u6gm449qjtkiujj6qdc.apps.googleusercontent.com';

/// The person closed Google's sign-in sheet; nothing to report.
class GoogleSignInCanceled implements Exception {
  const GoogleSignInCanceled();
}

/// Firebase proves the person's identity; FastAPI still owns the account,
/// the OTP check, Profile and Messages.
///
/// * Sign Up only goes to FastAPI, which emails the six-digit code. Nothing
///   is saved in Firebase until the email is verified.
/// * The first Sign In after verifying goes to FastAPI with the password;
///   FastAPI then creates the Firebase account (email already verified) and
///   the app signs in to Firebase with the same password.
/// * After that, Sign In uses Firebase and swaps the ID token for a Clicksone
///   session. The Firebase sign-in stays on, so chats, orders and
///   notifications use Firestore. Logout ends it.
/// * Seeded accounts (demo, team) stay FastAPI-only.
class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({required this.api, required this.identity})
    : _api = ApiAuthRepository(api);

  final ApiClient api;
  final FirebaseIdentityClient identity;
  final ApiAuthRepository _api;

  static const _notInFirebase = {
    'user-not-found',
    'invalid-credential',
    'wrong-password',
    'invalid-login-credentials',
    'INVALID_LOGIN_CREDENTIALS',
  };

  @override
  Future<SignUpResult> signUp(String name, String email, String password) =>
      _api.signUp(name, email, password);

  @override
  Future<AuthSession> signIn(String email, String password) async {
    final String idToken;
    try {
      idToken = await identity.signIn(email, password);
    } on FirebaseAuthException catch (error) {
      if (_notInFirebase.contains(error.code)) {
        // Not in Firebase yet (or a wrong password): FastAPI decides.
        return _signInWithFastApi(email, password);
      }
      throw ApiException(_signInMessage(error));
    }
    return _session(idToken);
  }

  Future<AuthSession> _signInWithFastApi(String email, String password) async {
    final session = await _api.signIn(email, password);
    if (session.firebase) {
      // FastAPI just moved the account to Firebase: sign in there too. If
      // that fails the app still works, on the FastAPI chat.
      try {
        await identity.signIn(email, password);
      } on Exception catch (error) {
        debugPrint('Firebase sign-in after move failed: ${error.runtimeType}');
        await identity.signOut();
      }
    }
    return session;
  }

  @override
  Future<AuthSession> signInWithGoogle() async =>
      _session(await identity.signInWithGoogle());

  /// Swaps the Firebase ID token for a Clicksone session. Firebase stays
  /// signed in only when the session was given.
  Future<AuthSession> _session(String idToken) async {
    try {
      return await api.firebaseSession(idToken);
    } on Exception {
      await identity.signOut();
      rethrow;
    }
  }

  /// FastAPI emails its own reset link to accounts it manages; Firebase
  /// emails its link to accounts whose password is in Firebase. The answer is
  /// the same either way, so it never shows whether an account exists.
  @override
  Future<void> requestPasswordReset(String email) async {
    await _api.requestPasswordReset(email);
    try {
      await identity.sendPasswordReset(email);
    } on FirebaseAuthException catch (error) {
      debugPrint('Firebase reset email not sent: ${error.code}');
    }
  }

  @override
  Future<void> confirmPasswordReset(String token, String password) =>
      _api.confirmPasswordReset(token, password);

  @override
  Future<String> verifyEmail(String email, String code) =>
      _api.verifyEmail(email, code);

  @override
  Future<String> resendVerificationCode(String email) =>
      _api.resendVerificationCode(email);

  static String _signInMessage(FirebaseAuthException error) =>
      switch (error.code) {
        'too-many-requests' =>
          'Too many attempts. Please wait a moment and try again.',
        'user-disabled' => 'This account has been disabled.',
        'network-request-failed' => 'Unable to reach the sign-in service.',
        _ => 'Sign in failed. Please try again.',
      };
}
