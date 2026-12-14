import '../../../core/api/api_client.dart';
import '../models/auth_session.dart';

abstract interface class AuthRepository {
  Future<AuthSession> signIn(String email, String password);
  Future<void> requestPasswordReset(String email);
  Future<void> confirmPasswordReset(String token, String password);
}

class ApiAuthRepository implements AuthRepository {
  const ApiAuthRepository(this.api);

  final ApiClient api;

  @override
  Future<AuthSession> signIn(String email, String password) =>
      api.login(email, password);

  @override
  Future<void> requestPasswordReset(String email) =>
      api.requestPasswordReset(email);

  @override
  Future<void> confirmPasswordReset(String token, String password) =>
      api.confirmPasswordReset(token, password);
}
