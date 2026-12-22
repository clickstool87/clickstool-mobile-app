import 'dart:convert';

import 'package:flutter/material.dart';

import '../core/api/api_client.dart';
import '../core/session/session_store.dart';
import '../core/firebase/firebase_setup.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/auth/data/firebase_auth_repository.dart';
import '../features/auth/models/auth_session.dart';
import '../features/auth/screens/launch_screen.dart';
import '../features/messages/data/firestore_notifications.dart';
import '../features/messages/data/messages_repository.dart';
import '../features/messages/models/app_notification.dart';
import '../features/orders/data/orders_repository.dart';
import 'apex_intro_gate.dart';
import 'app_shell.dart';

class SessionGate extends StatefulWidget {
  const SessionGate({
    required this.api,
    required this.sessionStore,
    this.introBuilder,
    super.key,
  });

  final ApiClient api;
  final SessionStore sessionStore;

  /// Replaces the first-launch intro for a guest start, for tests.
  @visibleForTesting
  final Widget Function(Widget welcome)? introBuilder;

  @override
  State<SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<SessionGate> {
  String? _token;
  bool _loading = true;
  bool _openedAsGuest = false;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    var token = await widget.sessionStore.readToken();
    if (token != null && tokenExpired(token)) {
      // An old sign-in: go back to Sign In instead of showing errors.
      await widget.sessionStore.clear();
      token = null;
    }
    // Signed out of the app: don't keep a Firebase sign-in either.
    if (token == null) await FirebaseSetup.signOut();
    if (mounted) {
      setState(() {
        _token = token;
        _openedAsGuest = token == null;
        _loading = false;
      });
    }
  }

  void _authenticated(AuthSession session) {
    setState(() {
      _openedAsGuest = false;
      _token = session.accessToken;
    });
  }

  /// Logout: forget the stored session, then show the signed-out screen.
  /// A refresh finds no token, so Home stays closed until the next sign-in.
  Future<void> _signOut() async {
    await widget.sessionStore.clear();
    clearSignedInData();
    await FirebaseSetup.signOut();
    if (mounted) setState(() => _token = null);
  }

  /// Delete account: the API removes it everywhere, then this device signs
  /// out. Errors go back to Settings, which shows them.
  Future<void> _deleteAccount() async {
    final token = _token;
    if (token == null) return;
    await widget.api.deleteAccount(token);
    await _signOut();
  }

  AuthRepository get _authRepository => FirebaseSetup.ready
      ? FirebaseAuthRepository(
          api: widget.api,
          identity: FirebaseAuthIdentityClient(),
        )
      : ApiAuthRepository(widget.api);

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const ColoredBox(color: ApexIntroGate.background);
    }
    final auth = _authRepository;
    if (_token != null) {
      return MainShell(
        api: widget.api,
        accessToken: _token!,
        authRepository: auth,
        onSignOut: _signOut,
        onDeleteAccount: _deleteAccount,
      );
    }
    final welcome = LaunchScreen(
      authRepository: auth,
      sessionStore: widget.sessionStore,
      onAuthenticated: _authenticated,
    );
    if (!_openedAsGuest) return welcome;
    final intro = widget.introBuilder;
    if (intro != null) return intro(welcome);
    return ApexIntroGate(welcome: welcome);
  }
}

/// True when a Clicksone access token (a JWT) has passed its expiry time,
/// Only the expiry is read here; a token that can't be read is left for the
/// API to judge.
bool tokenExpired(String token, {DateTime? now}) {
  try {
    final payload = token.split('.')[1];
    final claims =
        jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(payload))))
            as Map<String, dynamic>;
    final exp = claims['exp'];
    if (exp is! num) return false;
    final expiry = DateTime.fromMillisecondsSinceEpoch(exp.toInt() * 1000);
    return !(now ?? DateTime.now()).isBefore(expiry);
  } on Object {
    return false;
  }
}

/// Forgets everything the app holds in memory for the signed-in account
/// (notifications, demo orders, the chat link), so the next account on this
/// phone sees only its own data.
void clearSignedInData() {
  FirestoreNotifications.reset(appNotifications);
  DemoOrdersRepository.instance.clear();
  MessagesRepository.current = null;
}
