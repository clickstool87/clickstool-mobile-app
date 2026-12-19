import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/theme.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/api/api_client.dart';
import '../../../core/session/session_store.dart';
import '../../../shared/widgets/app_alert.dart';
import '../../../shared/widgets/auth_field.dart';
import '../../../shared/widgets/brand_mark.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/press_feedback.dart';
import '../data/auth_repository.dart';
import '../data/firebase_auth_repository.dart' show GoogleSignInCanceled;
import '../models/auth_session.dart';
import 'forgot_password_screen.dart';
import 'sign_up_screen.dart';
import 'verify_email_screen.dart';
import '../../../shared/widgets/app_back_button.dart';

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

  /// Sign In and Sign Up share this page: the tabs swap the fields in place.
  bool _signUpMode = false;

  void _setSignUpMode(bool value) {
    if (_signUpMode == value) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _signUpMode = value);
  }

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

  /// Sign Up and Verify pop back to this screen and hand over the email and
  /// any message, so the stack stays Launch -> Sign In.
  void _backFromAuthFlow(String email, String? message) {
    if (!mounted) return;
    setState(() => _signUpMode = false);
    _emailController.text = email;
    _passwordController.clear();
    if (message != null) {
      _showPendingMessage(message, tone: AlertTone.success);
    }
  }

  void _openVerifyEmail(String email) {
    Navigator.of(context).push(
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
          onReturnToSignIn: _backFromAuthFlow,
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

  void _showPendingMessage(
    String message, {
    AlertTone tone = AlertTone.error,
  }) => showAppAlert(context, message, tone: tone);

  @override
  Widget build(BuildContext context) {
    // White status bar icons over the dark header.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: ClicksoneColors.background,
        // The header runs up under the status bar and the white card runs
        // down to the bottom edge; each adds that inset itself.
        body: PopScope(
          // Back from the Sign Up tab returns to Sign In first.
          canPop: !_signUpMode,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _setSignUpMode(false);
          },
          child: CustomScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Column(
                  children: [
                    _Header(
                      signUp: _signUpMode,
                      onBack: () => Navigator.of(context).maybePop(),
                    ),
                    Expanded(
                      child: _signUpMode
                          ? SignUpForm(
                              key: const ValueKey('sign-up-form'),
                              authRepository: widget.authRepository,
                              sessionStore: widget.sessionStore,
                              onAuthenticated: widget.onAuthenticated,
                              onReturnToSignIn: _backFromAuthFlow,
                              onSignIn: () => _setSignUpMode(false),
                              top: _AuthTabs(
                                signUp: true,
                                onChanged: _setSignUpMode,
                              ),
                            )
                          : _FormCard(
                              formKey: _formKey,
                              emailController: _emailController,
                              passwordController: _passwordController,
                              passwordVisible: _passwordVisible,
                              onTogglePassword: () {
                                setState(
                                  () => _passwordVisible = !_passwordVisible,
                                );
                              },
                              emailValidator: _validateEmail,
                              passwordValidator: _validatePassword,
                              onSubmit: _submit,
                              isSubmitting: _isSubmitting,
                              onTabChanged: _setSignUpMode,
                              onPending: _showPendingMessage,
                              onGoogle: _signInWithGoogle,
                              onForgotPassword: _openForgotPassword,
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onBack, this.signUp = false});

  final VoidCallback onBack;
  final bool signUp;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: ClicksoneColors.headerDecoration,
      padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
      child: SizedBox(
        // Shorter on small phones.
        height: (MediaQuery.sizeOf(context).height * 0.26).clamp(180.0, 225.0),
        child: Stack(
          children: [
            Positioned(
              top: 8,
              left: 16,
              child: AppBackButton(
                onPressed: onBack,
                tooltip: 'Back to Launch',
              ),
            ),
            Align(
              alignment: const Alignment(0, 0.05),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const BrandMark(compact: true, emblem: true),
                  const SizedBox(height: 14),
                  Text(
                    signUp ? 'Create your account' : 'Welcome back',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    signUp
                        ? 'Join your creative universe'
                        : 'Sign in to your creative universe',
                    style: const TextStyle(
                      color: Color(0xFFD9D3E6),
                      fontSize: 14,
                    ),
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
    required this.onTabChanged,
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
  final ValueChanged<bool> onTabChanged;
  final ValueChanged<String> onPending;
  final VoidCallback onGoogle;
  final VoidCallback onForgotPassword;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        24,
        24,
        24,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _AuthTabs(signUp: false, onChanged: onTabChanged),
            const SizedBox(height: 20),
            AuthField(
              controller: emailController,
              hintText: 'Email address',
              prefixIcon: Icons.email_outlined,
              keyboardType: TextInputType.emailAddress,
              validator: emailValidator,
            ),
            const SizedBox(height: 12),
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
                  padding: const EdgeInsets.only(top: 10, bottom: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  'Forgot Password?',
                  style: TextStyle(
                    color: context.colors.accentText,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            GradientButton(
              label: isSubmitting ? 'Signing in' : 'Sign In',
              loading: isSubmitting,
              onPressed: isSubmitting ? null : onSubmit,
            ),
            const SizedBox(height: 18),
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
                      fontSize: 13,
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
            const SizedBox(height: 14),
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
  const _AuthTabs({required this.signUp, required this.onChanged});

  final bool signUp;

  /// Called with true for Sign Up, false for Sign In.
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: context.colors.isDark
            ? context.colors.surfaceMuted
            : const Color(0xFFF4F1FA),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Expanded(
            child: _TabButton(
              label: 'Sign In',
              active: !signUp,
              onPressed: () => onChanged(false),
            ),
          ),
          Expanded(
            child: _TabButton(
              label: 'Sign Up',
              active: signUp,
              onPressed: () => onChanged(true),
            ),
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
      onPressed: withSelectHaptic(onPressed),
      style: TextButton.styleFrom(
        backgroundColor: active ? ClicksoneColors.purple : Colors.transparent,
        foregroundColor: active ? Colors.white : context.colors.mutedText,
        minimumSize: const Size(0, 40),
        padding: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        elevation: active ? 2 : 0,
        shadowColor: ClicksoneColors.purple.withValues(alpha: 0.4),
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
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
      onPressed: withTapHaptic(onPressed),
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
        minimumSize: const Size(0, 46),
        padding: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
      ),
      child: Text(label),
    );
  }
}
