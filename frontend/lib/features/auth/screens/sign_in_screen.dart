import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/api/api_client.dart';
import '../../../core/session/session_store.dart';
import '../../../shared/widgets/app_alert.dart';
import '../../../shared/widgets/auth_field.dart';
import '../../../shared/widgets/brand_mark.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../data/auth_repository.dart';
import '../data/firebase_auth_repository.dart' show GoogleSignInCanceled;
import '../models/auth_session.dart';
import 'forgot_password_screen.dart';
import 'sign_up_screen.dart';
import 'verify_email_screen.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({
    this.authRepository,
    this.sessionStore,
    this.onAuthenticated,
    this.initialEmail,
    this.confirmationMessage,
    super.key,
  });

  final AuthRepository? authRepository;
  final SessionStore? sessionStore;
  final ValueChanged<AuthSession>? onAuthenticated;
  final String? initialEmail;
  final String? confirmationMessage;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _passwordVisible = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialEmail != null) {
      _emailController.text = widget.initialEmail!;
    }
    if (widget.confirmationMessage != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _showPendingMessage(
            widget.confirmationMessage!,
            tone: AlertTone.success,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Email is required';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'Enter a valid email address';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) return 'Password is required';
    return null;
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (widget.authRepository == null) {
      _showPendingMessage(
        'Sign in is ready for backend integration.',
        tone: AlertTone.info,
      );
      return;
    }
    setState(() => _isSubmitting = true);
    try {
      final session = await widget.authRepository!.signIn(
        _emailController.text.trim(),
        _passwordController.text,
      );
      await widget.sessionStore?.saveToken(session.accessToken);
      if (mounted) {
        Navigator.of(context).pop();
        widget.onAuthenticated?.call(session);
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      if (error.statusCode == 403) {
        // A new account that has not entered its email code yet.
        _openVerifyEmail(_emailController.text.trim().toLowerCase());
      } else {
        _showPendingMessage(friendlyError(error));
      }
    } on Exception catch (error) {
      if (mounted) _showPendingMessage(friendlyError(error));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _signInWithGoogle() async {
    if (widget.authRepository == null) {
      _showPendingMessage('Sign in is ready for backend integration.');
      return;
    }
    setState(() => _isSubmitting = true);
    try {
      final session = await widget.authRepository!.signInWithGoogle();
      await widget.sessionStore?.saveToken(session.accessToken);
      if (mounted) {
        Navigator.of(context).pop();
        widget.onAuthenticated?.call(session);
      }
    } on GoogleSignInCanceled {
      // The person closed Google's sheet: stay here, say nothing.
    } on ApiException catch (error) {
      if (mounted) _showPendingMessage(friendlyError(error));
    } on Exception {
      if (mounted) {
        _showPendingMessage('Google sign-in did not work. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _openVerifyEmail(String email) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => VerifyEmailScreen(
          email: email,
          authRepository: widget.authRepository!,
          sessionStore: widget.sessionStore,
          onAuthenticated: widget.onAuthenticated,
          notice:
              'Please verify your email first. Enter your code or tap '
              'Resend code.',
          codeJustSent: false,
        ),
      ),
    );
  }

  void _openForgotPassword() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ForgotPasswordScreen(authRepository: widget.authRepository),
      ),
    );
  }

  void _openSignUp() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => SignUpScreen(
          authRepository: widget.authRepository,
          sessionStore: widget.sessionStore,
          onAuthenticated: widget.onAuthenticated,
        ),
      ),
    );
  }

  void _showPendingMessage(
    String message, {
    AlertTone tone = AlertTone.error,
  }) => showAppAlert(context, message, tone: tone);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ClicksoneColors.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.only(bottom: 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - 24,
                ),
                child: Column(
                  children: [
                    _Header(onBack: () => Navigator.of(context).maybePop()),
                    _FormCard(
                      formKey: _formKey,
                      emailController: _emailController,
                      passwordController: _passwordController,
                      passwordVisible: _passwordVisible,
                      onTogglePassword: () {
                        setState(() => _passwordVisible = !_passwordVisible);
                      },
                      emailValidator: _validateEmail,
                      passwordValidator: _validatePassword,
                      onSubmit: _submit,
                      isSubmitting: _isSubmitting,
                      onSignUp: _openSignUp,
                      onPending: _showPendingMessage,
                      onGoogle: _signInWithGoogle,
                      onForgotPassword: _openForgotPassword,
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: ClicksoneColors.headerDecoration,
      child: SizedBox(
        height: 205,
        child: Stack(
          children: [
            Positioned(
              top: 4,
              left: 8,
              child: IconButton(
                onPressed: onBack,
                tooltip: 'Back to Launch',
                icon: const Icon(AppIcons.back, color: Colors.white),
              ),
            ),
            const Align(
              alignment: Alignment(0, -0.24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  BrandMark(compact: true),
                  SizedBox(height: 14),
                  Text(
                    'Welcome back',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: 5),
                  Text(
                    'Sign in to your creative universe',
                    style: TextStyle(color: Color(0xFFC5BFD2), fontSize: 10),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FormCard extends StatelessWidget {
  const _FormCard({
    required this.formKey,
    required this.emailController,
    required this.passwordController,
    required this.passwordVisible,
    required this.onTogglePassword,
    required this.emailValidator,
    required this.passwordValidator,
    required this.onSubmit,
    required this.isSubmitting,
    required this.onSignUp,
    required this.onPending,
    required this.onGoogle,
    required this.onForgotPassword,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final bool passwordVisible;
  final VoidCallback onTogglePassword;
  final String? Function(String?) emailValidator;
  final String? Function(String?) passwordValidator;
  final VoidCallback onSubmit;
  final bool isSubmitting;
  final VoidCallback onSignUp;
  final ValueChanged<String> onPending;
  final VoidCallback onGoogle;
  final VoidCallback onForgotPassword;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 30),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _AuthTabs(onSignUp: onSignUp),
            const SizedBox(height: 18),
            AuthField(
              controller: emailController,
              hintText: 'Email address',
              prefixIcon: Icons.email_outlined,
              keyboardType: TextInputType.emailAddress,
              validator: emailValidator,
            ),
            const SizedBox(height: 10),
            AuthField(
              controller: passwordController,
              hintText: 'Password',
              prefixIcon: Icons.lock_outline,
              validator: passwordValidator,
              obscureText: !passwordVisible,
              onToggleVisibility: onTogglePassword,
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: onForgotPassword,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.only(top: 5),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  'Forgot Password?',
                  style: TextStyle(
                    color: context.colors.accentText,
                    fontSize: 9,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            GradientButton(
              label: isSubmitting ? 'Signing in' : 'Sign In',
              loading: isSubmitting,
              onPressed: isSubmitting ? null : onSubmit,
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Divider(
                    color: context.colors.isDark
                        ? context.colors.border
                        : const Color(0xFFE8E4ED),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text(
                    'or continue with',
                    style: TextStyle(
                      color: context.colors.mutedText.withValues(alpha: 0.8),
                      fontSize: 9,
                    ),
                  ),
                ),
                Expanded(
                  child: Divider(
                    color: context.colors.isDark
                        ? context.colors.border
                        : const Color(0xFFE8E4ED),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _ProviderButton(
                    label: 'G  Google',
                    onPressed: onGoogle,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: _ProviderButton(
                    label: 'Apple',
                    dark: true,
                    onPressed: () => onPending('Apple sign-in is pending.'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AuthTabs extends StatelessWidget {
  const _AuthTabs({required this.onSignUp});

  final VoidCallback onSignUp;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: context.colors.isDark
            ? context.colors.surfaceMuted
            : const Color(0xFFF4F1FA),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Expanded(
            child: _TabButton(label: 'Sign In', active: true, onPressed: () {}),
          ),
          Expanded(
            child: _TabButton(label: 'Sign Up', onPressed: onSignUp),
          ),
        ],
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.label,
    required this.onPressed,
    this.active = false,
  });

  final String label;
  final VoidCallback onPressed;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        backgroundColor: active ? ClicksoneColors.purple : Colors.transparent,
        foregroundColor: active ? Colors.white : context.colors.mutedText,
        minimumSize: const Size(0, 30),
        padding: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: Text(label, style: const TextStyle(fontSize: 10)),
    );
  }
}

class _ProviderButton extends StatelessWidget {
  const _ProviderButton({
    required this.label,
    required this.onPressed,
    this.dark = false,
  });

  final String label;
  final VoidCallback onPressed;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        backgroundColor: dark
            ? (context.colors.isDark
                  ? Colors.white
                  : ClicksoneColors.background)
            : (context.colors.isDark
                  ? context.colors.surfaceMuted
                  : const Color(0xFFF7F5FB)),
        foregroundColor: dark
            ? (context.colors.isDark
                  ? ClicksoneColors.background
                  : Colors.white)
            : context.colors.text,
        side: BorderSide(
          color: dark
              ? (context.colors.isDark
                    ? Colors.white
                    : ClicksoneColors.background)
              : (context.colors.isDark
                    ? context.colors.border
                    : const Color(0xFFE0DCE8)),
        ),
        minimumSize: const Size(0, 31),
        padding: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: const TextStyle(fontSize: 9, fontWeight: FontWeight.w600),
      ),
      child: Text(label),
    );
  }
}
