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
    var joined = false;
    try {
      // Opened from an invite email: sign in and join the team.
      member = await widget.auth.completeInviteLink(Uri.base);
      joined = member != null;
    } on Object catch (error) {
      _startError = csrSignInError(error);
    }
    member ??= await widget.auth.current();
    if (!mounted) return;
    setState(() {
      _member = member;
      _checking = false;
    });
    if (joined) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (_) => _ChoosePasswordDialog(auth: widget.auth),
        );
      });
    }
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
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _hidden = true;
  late String? _error = widget.initialError;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  String? _info;

  Future<void> _forgot() async {
    final email = _email.text.trim();
    if (email.isEmpty) {
      setState(
        () => _error = 'Type your email first, then tap Forgot password.',
      );
      return;
    }
    try {
      await widget.auth.resetPassword(email);
      setState(() {
        _error = null;
        _info =
            'If $email has an account, a link to choose a new password '
            'is on its way.';
      });
    } on Object catch (error) {
      setState(() => _error = csrSignInError(error));
    }
  }

  Future<void> _setUp() async {
    final message = await showDialog<String>(
      context: context,
      builder: (_) => _SetUpDialog(auth: widget.auth, email: _email.text),
    );
    if (message != null && mounted) {
      setState(() {
        _error = null;
        _info = message;
      });
    }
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
      _info = null;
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
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    key: const ValueKey('csr-forgot'),
                    onPressed: _forgot,
                    child: const Text('Forgot password?'),
                  ),
                ),
                if (_info != null)
                  Text(
                    _info!,
                    key: const ValueKey('csr-info'),
                    style: const TextStyle(color: Color(0xFF2F7D57)),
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
                const SizedBox(height: 18),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text(
                      'New CSR? ',
                      style: TextStyle(color: ClicksoneColors.mutedText),
                    ),
                    TextButton(
                      key: const ValueKey('csr-set-up'),
                      onPressed: _setUp,
                      child: const Text('Set up your account'),
                    ),
                  ],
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

/// For someone an admin added who has no Clicksone account yet: choose a
/// password, then verify the email from the link we send.
class _SetUpDialog extends StatefulWidget {
  const _SetUpDialog({required this.auth, required this.email});

  final CsrAuth auth;
  final String email;

  @override
  State<_SetUpDialog> createState() => _SetUpDialogState();
}

class _SetUpDialogState extends State<_SetUpDialog> {
  late final _email = TextEditingController(text: widget.email);
  final _password = TextEditingController();
  final _again = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (_email.text.trim().isEmpty) {
      setState(() => _error = 'Enter the email your admin added.');
      return;
    }
    if (_password.text.length < 8) {
      setState(() => _error = 'Use at least 8 characters for the password.');
      return;
    }
    if (_password.text != _again.text) {
      setState(() => _error = 'The two passwords do not match.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final message = await widget.auth.setUpAccount(
        _email.text,
        _password.text,
      );
      if (mounted) Navigator.pop(context, message);
    } on Object catch (error) {
      if (mounted) setState(() => _error = csrSignInError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Set up your CSR account'),
    content: SizedBox(
      width: 380,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Use the email your admin added. Already use the Clicksone app '
            'with it? Then just sign in, no need to set up.',
            style: TextStyle(color: ClicksoneColors.mutedText),
          ),
          const SizedBox(height: 16),
          TextField(
            key: const ValueKey('setup-email'),
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Email'),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('setup-password'),
            controller: _password,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'New password'),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('setup-again'),
            controller: _again,
            obscureText: true,
            onSubmitted: (_) => _create(),
            decoration: const InputDecoration(labelText: 'Password again'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: Color(0xFFD64545))),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: _busy ? null : () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        key: const ValueKey('setup-create'),
        onPressed: _busy ? null : _create,
        child: const Text('Create account'),
      ),
    ],
  );
}

/// Right after joining from an invite email: pick the password for signing
/// in next time.
class _ChoosePasswordDialog extends StatefulWidget {
  const _ChoosePasswordDialog({required this.auth});

  final CsrAuth auth;

  @override
  State<_ChoosePasswordDialog> createState() => _ChoosePasswordDialogState();
}

class _ChoosePasswordDialogState extends State<_ChoosePasswordDialog> {
  final _password = TextEditingController();
  final _again = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_password.text.length < 8) {
      setState(() => _error = 'Use at least 8 characters.');
      return;
    }
    if (_password.text != _again.text) {
      setState(() => _error = 'The two passwords do not match.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.auth.choosePassword(_password.text);
      if (mounted) Navigator.pop(context);
    } on Object catch (error) {
      if (mounted) setState(() => _error = csrSignInError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Welcome to the team'),
    content: SizedBox(
      width: 380,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Choose a password. Next time, sign in with your email and this '
            'password.',
            style: TextStyle(color: ClicksoneColors.mutedText),
          ),
          const SizedBox(height: 16),
          TextField(
            key: const ValueKey('choose-password'),
            controller: _password,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'New password'),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('choose-again'),
            controller: _again,
            obscureText: true,
            onSubmitted: (_) => _save(),
            decoration: const InputDecoration(labelText: 'Password again'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: Color(0xFFD64545))),
          ],
        ],
      ),
    ),
    actions: [
      FilledButton(
        key: const ValueKey('choose-save'),
        onPressed: _busy ? null : _save,
        child: const Text('Save password'),
      ),
    ],
  );
}
