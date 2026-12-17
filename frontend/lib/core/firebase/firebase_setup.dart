import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../firebase_options.dart';

/// Firebase Authentication.
///
/// On iOS and Android it starts with the project's own settings from
/// `lib/firebase_options.dart` (Firebase project "clicksone", made with
/// `flutterfire configure`). Build settings still work and take priority,
/// for example to point at another project or the Auth Emulator:
///
/// ```
/// --dart-define=FIREBASE_API_KEY=...
/// --dart-define=FIREBASE_APP_ID=...            (Android, iOS or web app id)
/// --dart-define=FIREBASE_PROJECT_ID=...
/// --dart-define=FIREBASE_MESSAGING_SENDER_ID=...
/// --dart-define=FIREBASE_AUTH_DOMAIN=...       (web)
/// --dart-define=FIREBASE_AUTH_EMULATOR=127.0.0.1:9099   (local testing only;
///                             on Android use adb reverse tcp:9099 tcp:9099)
/// ```
///
/// On platforms without settings in either place (web, desktop) the app
/// signs in through FastAPI only, as before.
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

  /// Whether build settings were given for Firebase.
  static bool get _fromBuildSettings =>
      _apiKey.isNotEmpty && _appId.isNotEmpty && _projectId.isNotEmpty;

  /// Whether this platform has settings in `firebase_options.dart`.
  static bool get _fromOptionsFile =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);

  static bool get configured => _fromBuildSettings || _fromOptionsFile;

  static FirebaseOptions get _options => _fromBuildSettings
      ? FirebaseOptions(
          apiKey: _apiKey,
          appId: _appId,
          projectId: _projectId,
          messagingSenderId: _senderId.isEmpty ? '0' : _senderId,
          authDomain: _authDomain.isEmpty ? null : _authDomain,
        )
      : DefaultFirebaseOptions.currentPlatform;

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
      await Firebase.initializeApp(options: _options);
      if (_emulator.isNotEmpty) {
        final split = _emulator.lastIndexOf(':');
        await FirebaseAuth.instance.useAuthEmulator(
          _emulator.substring(0, split),
          int.parse(_emulator.substring(split + 1)),
          // Android allows HTTP to loopback, which adb reverse forwards.
          automaticHostMapping: false,
        );
      }
      _ready = true;
    } on Exception catch (error) {
      // Keep the app usable with FastAPI sign-in if Firebase can't start.
      debugPrint('Firebase not started: ${error.runtimeType}');
    }
  }
}
