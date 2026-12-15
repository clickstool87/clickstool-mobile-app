import 'package:flutter/material.dart';

import '../core/api/api_client.dart';
import '../core/session/session_store.dart';
import '../core/firebase/firebase_setup.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/auth/data/firebase_auth_repository.dart';
import '../features/auth/models/auth_session.dart';
import '../features/auth/screens/launch_screen.dart';
import 'app_shell.dart';

class SessionGate extends StatefulWidget {
  const SessionGate({required this.api, required this.sessionStore, super.key});

  final ApiClient api;
  final SessionStore sessionStore;

  @override
  State<SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<SessionGate> {
  String? _token;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    final token = await widget.sessionStore.readToken();
    if (mounted) {
      setState(() {
        _token = token;
        _loading = false;
      });
    }
  }

  void _authenticated(AuthSession session) {
    setState(() => _token = session.accessToken);
  }

  /// Logout: forget the stored session, then show the signed-out screen.
  /// A refresh finds no token, so Home stays closed until the next sign-in.
  Future<void> _signOut() async {
    await widget.sessionStore.clear();
    await FirebaseSetup.signOut();
    if (mounted) setState(() => _token = null);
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
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final auth = _authRepository;
    if (_token != null) {
      return MainShell(
        api: widget.api,
        accessToken: _token!,
        authRepository: auth,
        onSignOut: _signOut,
      );
    }
    return LaunchScreen(
      authRepository: auth,
      sessionStore: widget.sessionStore,
      onAuthenticated: _authenticated,
    );
  }
}
