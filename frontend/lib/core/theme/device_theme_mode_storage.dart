import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'theme_controller.dart';

/// Saves the light/dark/system choice on the device, so the app opens in
/// the same mode next time. Uses `flutter_secure_storage`, which the app
/// already uses for the sign-in token.
class DeviceThemeModeStorage implements ThemeModeStorage {
  DeviceThemeModeStorage({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'clicksone.theme_mode';

  final FlutterSecureStorage _storage;

  @override
  Future<ThemeMode?> read() async {
    try {
      final saved = await _storage.read(key: _key);
      return ThemeMode.values.where((m) => m.name == saved).firstOrNull;
    } catch (_) {
      // No storage (tests, some desktop builds): fall back to the default.
      return null;
    }
  }

  @override
  Future<void> write(ThemeMode mode) async {
    try {
      await _storage.write(key: _key, value: mode.name);
    } catch (_) {
      // Not saved; the app still switches for this session.
    }
  }
}
