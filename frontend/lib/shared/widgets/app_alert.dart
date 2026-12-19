import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/api/api_client.dart';
import '../../core/icons/app_icons.dart';
import '../../core/theme/app_colors.dart';

/// What an alert is telling the person.
enum AlertTone { error, success, info }

/// A clear coloured box with an icon: red for errors, green for success.
/// Used inside forms (sign in, sign up...) and by [showAppAlert].
class AppAlertBanner extends StatelessWidget {
  const AppAlertBanner({
    required this.message,
    this.tone = AlertTone.error,
    this.onClose,
    super.key,
  });

  final String message;
  final AlertTone tone;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (Color accent, IconData icon) = switch (tone) {
      AlertTone.error => (c.danger, AppIcons.error),
      AlertTone.success => (c.success, AppIcons.verified),
      AlertTone.info => (c.primary, AppIcons.info),
    };
    final background = Color.alphaBlend(
      accent.withValues(alpha: c.isDark ? 0.22 : 0.10),
      c.surface,
    );
    final textColor = c.isDark
        ? c.text
        : Color.lerp(accent, Colors.black, 0.35)!;
    return Semantics(
      liveRegion: true,
      label: tone == AlertTone.error ? 'Error' : null,
      child: Container(
        key: const ValueKey('app-alert'),
        padding: EdgeInsets.fromLTRB(12, 10, onClose == null ? 12 : 4, 10),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: accent.withValues(alpha: 0.55)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(icon, color: accent, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Text(
                  message,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                  ),
                ),
              ),
            ),
            if (onClose != null)
              IconButton(
                onPressed: onClose,
                tooltip: 'Dismiss',
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                icon: Icon(AppIcons.close, size: 18, color: textColor),
              ),
          ],
        ),
      ),
    );
  }
}

/// Shows [message] in a coloured box near the bottom of the screen (above the
/// keyboard). Errors stay a little longer so they can be read.
void showAppAlert(
  BuildContext context,
  String message, {
  AlertTone tone = AlertTone.error,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.transparent,
        elevation: 0,
        padding: EdgeInsets.zero,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        duration: Duration(seconds: tone == AlertTone.error ? 5 : 3),
        content: Material(
          color: Colors.transparent,
          elevation: 6,
          shadowColor: Colors.black26,
          borderRadius: BorderRadius.circular(12),
          child: AppAlertBanner(
            message: message,
            tone: tone,
            onClose: messenger.hideCurrentSnackBar,
          ),
        ),
      ),
    );
}

/// Turns any error into a short sentence a customer understands, instead of
/// "Exception: ..." or a status code.
String friendlyError(Object error) {
  if (error is ApiException) return _apiMessage(error);
  if (error is FirebaseAuthException) return _authMessage(error.code);
  if (error is FirebaseException) {
    return switch (error.code) {
      'permission-denied' => 'You do not have access to this.',
      'unavailable' || 'deadline-exceeded' => _offline,
      'not-found' => 'This item could not be found. It may have been removed.',
      _ => _generic,
    };
  }
  if (error is TimeoutException) return _offline;
  final text = error.toString().replaceFirst(RegExp(r'^\w*Exception:\s*'), '');
  if (text.contains('SocketException') || text.contains('ClientException')) {
    return _offline;
  }
  // Short plain sentences (our own messages) are shown as they are.
  final looksTechnical =
      text.isEmpty ||
      text.length > 160 ||
      text.contains('Instance of') ||
      text.contains('Error:') ||
      text.contains('{');
  return looksTechnical ? _generic : text;
}

const _offline =
    'Could not connect to Clicksone. Check your internet connection and try again.';
const _generic = 'Something went wrong. Please try again.';

String _apiMessage(ApiException error) {
  final message = error.message.trim();
  switch (message) {
    case 'Unable to reach Clicksone API.':
      return _offline;
    case 'Invalid email or password':
      return 'Incorrect email or password. Please try again.';
    case 'Invalid or expired token':
    case 'Authentication required':
    case 'Invalid or expired sign-in':
      return 'Your session has ended. Please sign in again.';
    case 'Reset token is invalid or expired':
      return 'This reset link has expired or was already used. Please request a new one.';
    case 'The API request failed.':
    case '':
      if (error.statusCode == 429) {
        return 'Too many attempts. Please wait a few minutes and try again.';
      }
      return error.statusCode != null && error.statusCode! >= 500
          ? 'The server had a problem. Please try again in a moment.'
          : _generic;
  }
  return message;
}

String _authMessage(String code) => switch (code) {
  'invalid-credential' ||
  'wrong-password' ||
  'user-not-found' ||
  'invalid-login-credentials' =>
    'Incorrect email or password. Please try again.',
  'invalid-email' => 'Enter a valid email address.',
  'user-disabled' => 'This account has been disabled.',
  'too-many-requests' =>
    'Too many attempts. Please wait a moment and try again.',
  'network-request-failed' => _offline,
  'email-already-in-use' => 'An account with this email already exists.',
  'weak-password' => 'Choose a stronger password.',
  'requires-recent-login' => 'Please sign in again and try once more.',
  _ => _generic,
};
