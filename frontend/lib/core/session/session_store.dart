import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SessionStore {
  SessionStore({FlutterSecureStorage? storage, bool memoryOnly = false})
    : _storage = storage,
      _memoryOnly = memoryOnly;

  static const _tokenKey = 'clicksone.access_token';

  final FlutterSecureStorage? _storage;
  final bool _memoryOnly;
  String? _memoryToken;

  Future<String?> readToken() async {
    if (_memoryOnly) return _memoryToken;
    try {
      return await (_storage ?? const FlutterSecureStorage()).read(
        key: _tokenKey,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> saveToken(String token) async {
    if (_memoryOnly) {
      _memoryToken = token;
      return;
    }
    await (_storage ?? const FlutterSecureStorage()).write(
      key: _tokenKey,
      value: token,
    );
  }

  Future<void> clear() async {
    _memoryToken = null;
    if (_memoryOnly) return;
    try {
      await (_storage ?? const FlutterSecureStorage()).delete(key: _tokenKey);
    } catch (_) {}
  }
}
