import 'package:flutter/material.dart';

import '../app/theme.dart';
import 'data/csr_auth.dart';
import 'data/csr_models.dart';
import 'data/csr_repository.dart';
import 'screens/csr_shell.dart';

/// The Clicksone CSR dashboard: a small web app for the support team, on the
/// same Firebase data as the mobile app.
class CsrApp extends StatelessWidget {
  const CsrApp({required this.auth, required this.repositoryFor, super.key});

  final CsrAuth auth;
  final CsrRepository Function(CsrMember member) repositoryFor;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Clicksone CSR',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: ClicksoneColors.purple,
        primary: ClicksoneColors.purple,
        surface: Colors.white,
      ),
      scaffoldBackgroundColor: const Color(0xFFF6F4FB),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFF5F1FF),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    ),
    home: _Gate(auth: auth, repositoryFor: repositoryFor),
  );
}

class _Gate extends StatefulWidget {
  const _Gate({required this.auth, required this.repositoryFor});

  final CsrAuth auth;
  final CsrRepository Function(CsrMember member) repositoryFor;

  @override
  State<_Gate> createState() => _GateState();
}

class _GateState extends State<_Gate> {
  CsrMember? _member;
  bool _checking = true;

  @override
  void initState() {
    super.initState();
    widget.auth.current().then((member) {
      if (mounted) {
        setState(() {
          _member = member;
          _checking = false;
        });
      }
    });
  }

  Future<void> _signOut() async {
    await widget.auth.signOut();
    if (mounted) setState(() => _member = null);
  }

  @override
  Widget build(BuildContext context) {
    final member = _member;
    if (_checking) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
      child: member == null
          ? CsrLoginScreen(
              key: const ValueKey('login'),
              auth: widget.auth,
              demo: widget.auth is DemoCsrAuth,
              onSignedIn: (member) => setState(() => _member = member),
            )
          : CsrShell(
              key: ValueKey(member.uid),
              member: member,
              repository: widget.repositoryFor(member),
              onSignOut: _signOut,
            ),
    );
  }
}

class CsrLoginScreen extends StatefulWidget {
  const CsrLoginScreen({
    required this.auth,
    required this.onSignedIn,
    this.demo = false,
    super.key,
  });

  final CsrAuth auth;
  final ValueChanged<CsrMember> onSignedIn;
  final bool demo;

  @override
  State<CsrLoginScreen> createState() => _CsrLoginScreenState();
}

class _CsrLoginScreenState extends State<CsrLoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _hidden = true;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    if (!widget.demo &&
        (_email.text.trim().isEmpty || _password.text.isEmpty)) {
      setState(() => _error = 'Enter your email and password.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final member = await widget.auth.signIn(_email.text, _password.text);
      widget.onSignedIn(member);
    } on Object catch (error) {
      if (mounted) setState(() => _error = csrSignInError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 860;
    final form = Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!wide) ...[
                  const _Logo(dark: false),
                  const SizedBox(height: 28),
                ],
                const Text(
                  'Team sign in',
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                const Text(
                  'For Clicksone customer support. Only accounts with CSR '
                  'access can sign in.',
                  style: TextStyle(color: ClicksoneColors.mutedText),
                ),
                if (widget.demo) ...[
                  const SizedBox(height: 16),
                  const _DemoNote(
                    'DEMO MODE: Firebase web sign-in is not connected yet. '
                    'This opens sample data only.',
                  ),
                ],
                const SizedBox(height: 24),
                TextField(
                  key: const ValueKey('csr-email'),
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(
                    labelText: 'Work email',
                    prefixIcon: Icon(Icons.mail_outline),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  key: const ValueKey('csr-password'),
                  controller: _password,
                  obscureText: _hidden,
                  autofillHints: const [AutofillHints.password],
                  onSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: 'Password',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      tooltip: _hidden ? 'Show password' : 'Hide password',
                      icon: Icon(
                        _hidden ? Icons.visibility_off : Icons.visibility,
                      ),
                      onPressed: () => setState(() => _hidden = !_hidden),
                    ),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    key: const ValueKey('csr-error'),
                    style: const TextStyle(color: Color(0xFFD64545)),
                  ),
                ],
                const SizedBox(height: 22),
                SizedBox(
                  height: 50,
                  child: FilledButton(
                    key: const ValueKey('csr-sign-in'),
                    onPressed: _busy ? null : _submit,
                    style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: _busy
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.4,
                              color: Colors.white,
                            ),
                          )
                        : Text(widget.demo ? 'Open demo' : 'Sign in'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return Scaffold(
      backgroundColor: Colors.white,
      body: wide
          ? Row(
              children: [
                const Expanded(child: _BrandPanel()),
                Expanded(child: form),
              ],
            )
          : form,
    );
  }
}

class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: RadialGradient(
        center: Alignment(-0.4, -0.6),
        radius: 1.4,
        colors: [Color(0xFF60449B), Color(0xFF3A2870), Color(0xFF100D20)],
        stops: [0, 0.5, 1],
      ),
    ),
    child: Padding(
      padding: const EdgeInsets.all(48),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Logo(dark: true),
          const Spacer(),
          const Text(
            'Every client.\nEvery project.\nOne place.',
            style: TextStyle(
              color: Colors.white,
              fontSize: 40,
              height: 1.15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Reply to chats, move orders along and keep clients updated: '
            'it all shows in their Clicksone app right away.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.75),
              fontSize: 15,
              height: 1.5,
            ),
          ),
        ],
      ),
    ),
  );
}

class _Logo extends StatelessWidget {
  const _Logo({required this.dark});

  final bool dark;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.asset(
          'assets/brand/clicksone-emblem.png',
          width: 38,
          height: 38,
          errorBuilder: (_, _, _) => const Icon(Icons.support_agent),
        ),
      ),
      const SizedBox(width: 10),
      Text(
        'Clicksone CSR',
        style: TextStyle(
          color: dark ? Colors.white : ClicksoneColors.text,
          fontSize: 18,
          fontWeight: FontWeight.w800,
        ),
      ),
    ],
  );
}

class _DemoNote extends StatelessWidget {
  const _DemoNote(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF4E0),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      text,
      style: const TextStyle(
        color: Color(0xFF8A5A00),
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}
