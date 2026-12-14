import 'package:flutter/material.dart';

import '../core/api/api_client.dart';
import '../core/session/session_store.dart';
import '../features/auth/data/auth_repository.dart';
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

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_token != null) {
      return MainShell(api: widget.api, accessToken: _token!);
    }
    final auth = ApiAuthRepository(widget.api);
    return LaunchScreen(
      authRepository: auth,
      sessionStore: widget.sessionStore,
      onAuthenticated: _authenticated,
    );
  }
}
