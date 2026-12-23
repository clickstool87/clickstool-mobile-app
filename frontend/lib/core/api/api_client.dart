import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../../features/auth/models/auth_session.dart';
import '../../features/messages/models/conversation.dart';
import '../../features/profile/models/profile.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient({String? baseUrl, http.Client? client})
    : baseUrl = _validatedBaseUrl(baseUrl ?? AppConfig.apiBaseUrl),
      _client = client ?? http.Client();

  final String baseUrl;
  final http.Client _client;

  Future<AuthSession> login(String email, String password) async {
    final data = await _send(
      'POST',
      '/api/v1/auth/login',
      body: {'email': email, 'password': password},
    );
    return AuthSession.fromJson(data);
  }

  Future<SignUpResult> signUp(
    String name,
    String email,
    String password,
  ) async {
    final data = await _send(
      'POST',
      '/api/v1/auth/signup',
      body: {'name': name, 'email': email, 'password': password},
    );
    return SignUpResult.fromJson(data as Map<String, dynamic>);
  }

  /// Swaps a Firebase ID token for a Clicksone session.
  Future<AuthSession> firebaseSession(String idToken) async {
    final data = await _send(
      'POST',
      '/api/v1/auth/firebase/session',
      body: {'id_token': idToken},
    );
    return AuthSession.fromJson(data);
  }

  Future<String> verifyEmail(String email, String code) async {
    final data = await _send(
      'POST',
      '/api/v1/auth/verify-email',
      body: {'email': email, 'code': code},
    );
    return data['message'] as String? ?? 'Email verified.';
  }

  Future<String> resendVerificationCode(String email) async {
    final data = await _send(
      'POST',
      '/api/v1/auth/verify-email/resend',
      body: {'email': email},
    );
    return data['message'] as String? ?? 'A new code has been sent.';
  }

  Future<Profile> fetchProfile(String token) async {
    final data = await _send('GET', '/api/v1/profile/me', token: token);
    return Profile.fromJson(data);
  }

  Future<List<Conversation>> fetchConversations(
    String token, {
    String search = '',
  }) async {
    final suffix = search.trim().isEmpty
        ? ''
        : '?search=${Uri.encodeQueryComponent(search.trim())}';
    final data = await _send(
      'GET',
      '/api/v1/messages/conversations$suffix',
      token: token,
    );
    return (data as List<dynamic>)
        .map((item) => Conversation.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<ConversationDetail> fetchConversation(
    String token,
    int conversationId,
  ) async {
    final data = await _send(
      'GET',
      '/api/v1/messages/conversations/$conversationId',
      token: token,
    );
    return ConversationDetail.fromJson(data as Map<String, dynamic>);
  }

  Future<Message> sendMessage(
    String token,
    int conversationId,
    String body,
  ) async {
    final data = await _send(
      'POST',
      '/api/v1/messages/conversations/$conversationId/messages',
      token: token,
      body: {'body': body},
    );
    return Message.fromJson(data as Map<String, dynamic>);
  }

  /// Deletes the signed-in account everywhere (Firebase sign-in, Firestore
  /// data and the API's records), so the email can be used again.
  Future<void> deleteAccount(String token) async {
    await _send('DELETE', '/api/v1/auth/account', token: token);
  }

  Future<void> requestPasswordReset(String email) async {
    await _send(
      'POST',
      '/api/v1/auth/password-reset/request',
      body: {'email': email},
    );
  }

  Future<void> confirmPasswordReset(String token, String password) async {
    await _send(
      'POST',
      '/api/v1/auth/password-reset/confirm',
      body: {'token': token, 'password': password},
    );
  }

  Future<dynamic> _send(
    String method,
    String path, {
    String? token,
    Map<String, dynamic>? body,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (token != null) headers['Authorization'] = 'Bearer $token';
    try {
      final response = switch (method) {
        'GET' =>
          await _client
              .get(uri, headers: headers)
              .timeout(const Duration(seconds: 8)),
        'POST' =>
          await _client
              .post(uri, headers: headers, body: jsonEncode(body ?? {}))
              .timeout(const Duration(seconds: 8)),
        // Deleting an account removes a lot of data: allow longer.
        'DELETE' =>
          await _client
              .delete(uri, headers: headers)
              .timeout(const Duration(seconds: 45)),
        _ => throw const ApiException('Unsupported HTTP method'),
      };
      final decoded = response.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final detail = decoded is Map<String, dynamic>
            ? decoded['detail']
            : null;
        final message = detail is String
            ? detail
            : validationMessage(detail) ?? 'The API request failed.';
        throw ApiException(message, statusCode: response.statusCode);
      }
      return decoded;
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException('Unable to reach Clicksone API.');
    }
  }
}

String _validatedBaseUrl(String value) {
  final normalized = value.replaceFirst(RegExp(r'/$'), '');
  final uri = Uri.tryParse(normalized);
  final isLocalDevelopmentHost =
      uri != null &&
      (uri.host == 'localhost' ||
          uri.host == '127.0.0.1' ||
          uri.host == '10.0.2.2');
  if (kReleaseMode &&
      !normalized.startsWith('https://') &&
      !isLocalDevelopmentHost) {
    throw StateError('Release builds require an HTTPS API_BASE_URL.');
  }
  return normalized;
}

/// FastAPI's 422 answer is a list of field problems; this turns the first
/// one into a sentence such as "Password must be at least 8 characters."
String? validationMessage(Object? detail) {
  if (detail is! List || detail.isEmpty || detail.first is! Map) return null;
  final problem = detail.first as Map;
  final loc = problem['loc'];
  final field = loc is List && loc.isNotEmpty ? '${loc.last}' : '';
  final name = switch (field) {
    'email' => 'Email',
    'password' || 'new_password' => 'Password',
    'name' => 'Name',
    'code' => 'Code',
    'body' => 'Message',
    _ => field.isEmpty ? '' : field[0].toUpperCase() + field.substring(1),
  };
  final ctx = problem['ctx'];
  final type = '${problem['type'] ?? ''}';
  if (field == 'email') return 'Enter a valid email address.';
  if (type == 'missing') return '$name is required.';
  if (type == 'string_too_short' && ctx is Map) {
    final min = ctx['min_length'];
    return min == 1
        ? '$name cannot be empty.'
        : '$name must be at least $min characters.';
  }
  if (type == 'string_too_long' && ctx is Map) {
    return '$name must be at most ${ctx['max_length']} characters.';
  }
  final msg = '${problem['msg'] ?? ''}'.replaceFirst('Value error, ', '');
  if (msg.isEmpty) return null;
  return name.isEmpty ? msg : '$name: $msg';
}
