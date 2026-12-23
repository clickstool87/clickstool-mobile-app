import '../../../core/api/api_client.dart';
import '../models/auth_session.dart';

abstract interface class AuthRepository {
  Future<AuthSession> signIn(String email, String password);

  /// Signs in with a Google account (needs Firebase). The first Google
  /// sign-in creates the Clicksone account.
  Future<AuthSession> signInWithGoogle();
  Future<SignUpResult> signUp(String name, String email, String password);
  Future<void> requestPasswordReset(String email);
  Future<void> confirmPasswordReset(String token, String password);
  Future<String> verifyEmail(String email, String code);
  Future<String> resendVerificationCode(String email);
}

/// Marks an [AuthRepository] whose new accounts verify their email by
/// opening a link (Firebase), not by typing a 6-digit code.
abstract interface class VerifiesByLink {
  /// Once the link was opened: a session for the account, so the app can go
  /// straight in. Null while the email is still unverified.
  Future<AuthSession?> sessionIfVerified();

  /// Cancels a sign-up whose email was not verified, so the address is
  /// not kept and can sign up again.
  Future<void> discardUnverified();
}

class ApiAuthRepository implements AuthRepository {
  const ApiAuthRepository(this.api);

  final ApiClient api;

  @override
  Future<AuthSession> signIn(String email, String password) =>
      api.login(email, password);

  @override
  Future<AuthSession> signInWithGoogle() async => throw const ApiException(
    'Google sign-in is not available right now. Please use email and password.',
  );

  @override
  Future<SignUpResult> signUp(String name, String email, String password) =>
      api.signUp(name, email, password);

  @override
  Future<void> requestPasswordReset(String email) =>
      api.requestPasswordReset(email);

  @override
  Future<void> confirmPasswordReset(String token, String password) =>
      api.confirmPasswordReset(token, password);

  @override
  Future<String> verifyEmail(String email, String code) =>
      api.verifyEmail(email, code);

  @override
  Future<String> resendVerificationCode(String email) =>
      api.resendVerificationCode(email);
}
