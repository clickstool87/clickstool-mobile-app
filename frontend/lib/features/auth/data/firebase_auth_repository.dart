import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/api/api_client.dart';
import '../models/auth_session.dart';
import 'auth_repository.dart';

/// The few Firebase Authentication calls the app needs. Behind an interface
/// so tests can run without the Firebase plugins.
abstract interface class FirebaseIdentityClient {
  /// Creates the account and returns its ID token.
  Future<String> createAccount(String email, String password);

  /// Signs in and returns a fresh ID token.
  Future<String> signIn(String email, String password);

  /// Removes the account that was just created (when the backend refused it).
  Future<void> deleteCurrentAccount();

  Future<void> signOut();
}

class FirebaseAuthIdentityClient implements FirebaseIdentityClient {
  FirebaseAuthIdentityClient([FirebaseAuth? auth])
    : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  @override
  Future<String> createAccount(String email, String password) async {
    final result = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    return (await result.user!.getIdToken())!;
  }

  @override
  Future<String> signIn(String email, String password) async {
    final result = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    // Forced refresh, so email_verified reflects the server-side update.
    return (await result.user!.getIdToken(true))!;
  }

  @override
  Future<void> deleteCurrentAccount() async => _auth.currentUser?.delete();

  @override
  Future<void> signOut() => _auth.signOut();
}

/// Firebase proves the person's identity; FastAPI still owns the account,
/// the OTP check, Profile and Messages.
///
/// * Sign Up creates the Firebase account, then the Clicksone account with
///   its ID token. FastAPI emails the six-digit code as before.
/// * Sign In uses Firebase, then swaps the ID token for a Clicksone session.
///   Accounts that only exist in FastAPI (existing and demo users) still
///   sign in with the FastAPI password.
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
  Future<SignUpResult> signUp(
    String name,
    String email,
    String password,
  ) async {
    final String idToken;
    try {
      idToken = await identity.createAccount(email, password);
    } on FirebaseAuthException catch (error) {
      throw ApiException(_signUpMessage(error));
    }
    try {
      return await api.signUp(name, email, password, firebaseIdToken: idToken);
    } on Exception {
      // The Clicksone account wasn't created: don't leave a Firebase orphan.
      await identity.deleteCurrentAccount();
      rethrow;
    } finally {
      await identity.signOut();
    }
  }

  @override
  Future<AuthSession> signIn(String email, String password) async {
    final String idToken;
    try {
      idToken = await identity.signIn(email, password);
    } on FirebaseAuthException catch (error) {
      if (_notInFirebase.contains(error.code)) {
        // Not a Firebase account (or a wrong password): FastAPI decides.
        return _api.signIn(email, password);
      }
      throw ApiException(_signInMessage(error));
    }
    try {
      return await api.firebaseSession(idToken);
    } finally {
      // The app uses the Clicksone session from here on.
      await identity.signOut();
    }
  }

  @override
  Future<void> requestPasswordReset(String email) =>
      _api.requestPasswordReset(email);

  @override
  Future<void> confirmPasswordReset(String token, String password) =>
      _api.confirmPasswordReset(token, password);

  @override
  Future<String> verifyEmail(String email, String code) =>
      _api.verifyEmail(email, code);

  @override
  Future<String> resendVerificationCode(String email) =>
      _api.resendVerificationCode(email);

  static String _signUpMessage(FirebaseAuthException error) =>
      switch (error.code) {
        'email-already-in-use' => 'An account with this email already exists.',
        'invalid-email' => 'Enter a valid email address',
        'weak-password' => 'Choose a stronger password.',
        'network-request-failed' => 'Unable to reach the sign-in service.',
        _ => 'Sign up failed. Please try again.',
      };

  static String _signInMessage(FirebaseAuthException error) =>
      switch (error.code) {
        'too-many-requests' =>
          'Too many attempts. Please wait a moment and try again.',
        'user-disabled' => 'This account has been disabled.',
        'network-request-failed' => 'Unable to reach the sign-in service.',
        _ => 'Sign in failed. Please try again.',
      };
}
