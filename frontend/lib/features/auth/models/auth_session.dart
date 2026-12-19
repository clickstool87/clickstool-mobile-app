class AuthSession {
  const AuthSession({
    required this.accessToken,
    required this.user,
    this.firebase = false,
  });

  final String accessToken;
  final AuthUser user;

  /// True when the account's password is in Firebase, so the app signs in to
  /// Firebase as well (chats, orders and notifications then use Firestore).
  final bool firebase;

  factory AuthSession.fromJson(Map<String, dynamic> json) {
    return AuthSession(
      accessToken: json['access_token'] as String,
      user: AuthUser.fromJson(json['user'] as Map<String, dynamic>),
      firebase: json['firebase'] as bool? ?? false,
    );
  }
}

/// What Sign Up returns: the new (pending) account and whether its code email went out.
class SignUpResult {
  const SignUpResult({
    required this.user,
    required this.message,
    this.codeSent = true,
  });

  final AuthUser user;
  final String message;
  final bool codeSent;

  factory SignUpResult.fromJson(Map<String, dynamic> json) => SignUpResult(
    user: AuthUser.fromJson(json['user'] as Map<String, dynamic>),
    message: json['message'] as String? ?? '',
    codeSent: json['code_sent'] as bool? ?? true,
  );
}

class AuthUser {
  const AuthUser({
    required this.id,
    required this.email,
    required this.name,
    this.location,
  });

  final int id;
  final String email;
  final String name;
  final String? location;

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    return AuthUser(
      id: json['id'] as int,
      email: json['email'] as String,
      name: json['name'] as String,
      location: json['location'] as String?,
    );
  }
}
