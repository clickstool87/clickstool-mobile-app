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

  String? _startError;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    CsrMember? member;
    try {
      // Opened from the emailed sign-in link.
      member = await widget.auth.completeSignInLink(Uri.base);
    } on Object catch (error) {
      _startError = csrSignInError(error);
    }
    // Signed in before on this browser: straight to the dashboard.
    member ??= await widget.auth.current();
    if (member != null) _startError = null;
    if (!mounted) return;
    setState(() {
      _member = member;
      _checking = false;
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
              initialError: _startError,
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
    this.initialError,
    super.key,
  });

  final CsrAuth auth;
  final ValueChanged<CsrMember> onSignedIn;
  final bool demo;

  /// E.g. an invite link that was already used.
  final String? initialError;

  @override
  State<CsrLoginScreen> createState() => _CsrLoginScreenState();
}

class _CsrLoginScreenState extends State<CsrLoginScreen> {
  bool _busy = false;
  late String? _error = widget.initialError;
  String? _info;

  Future<void> _google() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      final member = await widget.auth.signInWithGoogle();
      widget.onSignedIn(member);
    } on Object catch (error) {
      if (mounted) setState(() => _error = csrSignInError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _emailLink() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      await widget.auth.sendSignInLink();
      if (mounted) {
        setState(
          () => _info =
              'A sign-in link is on its way to the Clicksone Gmail. Open it '
              'in this browser and the dashboard opens.',
        );
      }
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
                'Sign in once with the Clicksone Gmail. This browser stays '
                'signed in, so next time the dashboard opens straight away.',
                style: TextStyle(color: ClicksoneColors.mutedText),
              ),
              if (widget.demo) ...[
                const SizedBox(height: 16),
                const _DemoNote(
                  'DEMO MODE: Firebase web sign-in is not connected yet. '
                  'This opens sample data only.',
                ),
              ],
              const SizedBox(height: 28),
              SizedBox(
                height: 52,
                child: FilledButton.icon(
                  key: const ValueKey('csr-sign-in'),
                  onPressed: _busy ? null : _google,
                  style: FilledButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: _busy
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'G',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 18,
                          ),
                        ),
                  label: Text(
                    widget.demo ? 'Open demo' : 'Continue with Google',
                  ),
                ),
              ),
              if (!widget.demo) ...[
                const SizedBox(height: 12),
                SizedBox(
                  height: 50,
                  child: OutlinedButton.icon(
                    key: const ValueKey('csr-email-link'),
                    onPressed: _busy ? null : _emailLink,
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.mail_outline),
                    label: const Text('Email me a sign-in link'),
                  ),
                ),
              ],
              if (_info != null) ...[
                const SizedBox(height: 16),
                Text(
                  _info!,
                  key: const ValueKey('csr-info'),
                  style: const TextStyle(color: Color(0xFF2F7D57)),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 16),
                Text(
                  _error!,
                  key: const ValueKey('csr-error'),
                  style: const TextStyle(color: Color(0xFFD64545)),
                ),
              ],
            ],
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
