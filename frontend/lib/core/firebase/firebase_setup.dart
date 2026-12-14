import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Firebase Authentication, switched on by build settings:
///
/// ```
/// --dart-define=FIREBASE_API_KEY=...
/// --dart-define=FIREBASE_APP_ID=...            (Android, iOS or web app id)
/// --dart-define=FIREBASE_PROJECT_ID=...
/// --dart-define=FIREBASE_MESSAGING_SENDER_ID=...
/// --dart-define=FIREBASE_AUTH_DOMAIN=...       (web)
/// --dart-define=FIREBASE_AUTH_EMULATOR=127.0.0.1:9099   (local testing only;
///                                               10.0.2.2:9099 on the Android emulator)
/// ```
///
/// Without them the app signs in through FastAPI only, as before. The same
/// shared Dart code runs on Android, iOS and web; options are passed
/// explicitly, so no generated firebase_options.dart is needed.
abstract final class FirebaseSetup {
  static const _apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const _appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const _projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const _senderId = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
  );
  static const _authDomain = String.fromEnvironment('FIREBASE_AUTH_DOMAIN');
  static const _emulator = String.fromEnvironment('FIREBASE_AUTH_EMULATOR');

  static bool _ready = false;

  /// True once Firebase started; sign-up and sign-in then go through it.
  static bool get ready => _ready;

  static bool get configured =>
      _apiKey.isNotEmpty && _appId.isNotEmpty && _projectId.isNotEmpty;

  /// Ends any Firebase sign-in on this device (used by Logout).
  static Future<void> signOut() async {
    if (!_ready) return;
    try {
      await FirebaseAuth.instance.signOut();
    } on Exception catch (error) {
      debugPrint('Firebase sign-out failed: ${error.runtimeType}');
    }
  }

  static Future<void> initialize() async {
    if (!configured || _ready) return;
    if (kReleaseMode && _emulator.isNotEmpty) {
      throw StateError('Release builds cannot use the Firebase Auth Emulator.');
    }
    try {
      await Firebase.initializeApp(
        options: FirebaseOptions(
          apiKey: _apiKey,
          appId: _appId,
          projectId: _projectId,
          messagingSenderId: _senderId.isEmpty ? '0' : _senderId,
          authDomain: _authDomain.isEmpty ? null : _authDomain,
        ),
      );
      if (_emulator.isNotEmpty) {
        final split = _emulator.lastIndexOf(':');
        await FirebaseAuth.instance.useAuthEmulator(
          _emulator.substring(0, split),
          int.parse(_emulator.substring(split + 1)),
        );
      }
      _ready = true;
    } on Exception catch (error) {
      // Keep the app usable with FastAPI sign-in if Firebase can't start.
      debugPrint('Firebase not started: ${error.runtimeType}');
    }
  }
}
