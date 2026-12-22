import 'package:flutter/material.dart';
import '../../../shared/widgets/motion.dart';
import 'package:flutter/services.dart';

import '../../../app/theme.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/session/session_store.dart';
import '../../../shared/widgets/app_alert.dart';
import '../../../shared/widgets/app_back_button.dart';
import '../../../shared/widgets/auth_field.dart';
import '../../../shared/widgets/brand_mark.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../data/auth_repository.dart';
import '../models/auth_session.dart';
import '../validation/password_validator.dart';
import '../widgets/password_strength_indicator.dart';
import 'sign_in_screen.dart';
import 'verify_email_screen.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({
    this.authRepository,
    this.sessionStore,
    this.onAuthenticated,
    this.onReturnToSignIn,
    super.key,
  });

  final AuthRepository? authRepository;
  final SessionStore? sessionStore;
  final ValueChanged<AuthSession>? onAuthenticated;

  /// Set when Sign In opened this screen: going back pops to that Sign In
  /// (with the email filled and [message] shown) instead of stacking a new one.
  final void Function(String email, String? message)? onReturnToSignIn;

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  void _returnToSignIn() {
    final navigator = Navigator.of(context);
    if (widget.onReturnToSignIn != null && navigator.canPop()) {
      navigator.pop();
      return;
    }
    navigator.pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => SignInScreen(
          authRepository: widget.authRepository,
          sessionStore: widget.sessionStore,
          onAuthenticated: widget.onAuthenticated,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // White status bar icons over the dark header.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: ClicksoneColors.background,
        body: CustomScrollView(
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Column(
                children: [
                  _SignUpHeader(onBack: _returnToSignIn),
                  Expanded(
                    child: SignUpForm(
                      authRepository: widget.authRepository,
                      sessionStore: widget.sessionStore,
                      onAuthenticated: widget.onAuthenticated,
                      onReturnToSignIn: widget.onReturnToSignIn,
                      onSignIn: _returnToSignIn,
                      replaceRoute: true,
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

/// The sign-up fields in a white card. Sign In shows it in place when the
/// Sign Up tab is chosen; [top] is drawn above the fields (the tabs there).
class SignUpForm extends StatefulWidget {
  const SignUpForm({
    required this.onSignIn,
    this.authRepository,
    this.sessionStore,
    this.onAuthenticated,
    this.onReturnToSignIn,
    this.top,
    this.replaceRoute = false,
    super.key,
  });

  final AuthRepository? authRepository;
  final SessionStore? sessionStore;
  final ValueChanged<AuthSession>? onAuthenticated;
  final void Function(String email, String? message)? onReturnToSignIn;

  /// "Already have an account? Sign In".
  final VoidCallback onSignIn;

  /// Shown above the fields instead of the "Sign up" title.
  final Widget? top;

  /// Replace this page with Verify (the standalone Sign Up page) instead of
  /// opening Verify on top (Sign In with the form in place).
  final bool replaceRoute;

  @override
  State<SignUpForm> createState() => _SignUpFormState();
}

class _SignUpFormState extends State<SignUpForm> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _passwordVisible = false;
  bool _confirmVisible = false;
  bool _isSubmitting = false;
  String? _feedback;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  String? _validateName(String? value) {
    if (value == null || value.trim().isEmpty) return 'Full name is required';
    if (value.trim().length < 2) return 'Enter your full name';
    return null;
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
    return validatePasswordPolicy(value);
  }

  String? _validateConfirmation(String? value) {
    if (value == null || value.isEmpty) return 'Please confirm your password';
    if (value != _passwordController.text) return 'Passwords do not match';
    return null;
  }

  Future<void> _submit() async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (widget.authRepository == null) {
      setState(() => _feedback = 'Sign up is ready for backend integration.');
      return;
    }
    setState(() {
      _isSubmitting = true;
      _feedback = null;
    });
    try {
      final result = await widget.authRepository!.signUp(
        _nameController.text.trim(),
        _emailController.text.trim(),
        _passwordController.text,
      );
      if (!mounted) return;
      final route = MaterialPageRoute<void>(
        builder: (_) => VerifyEmailScreen(
          // The code goes to the address the account was registered with.
          email: result.user.email,
          authRepository: widget.authRepository!,
          sessionStore: widget.sessionStore,
          onAuthenticated: widget.onAuthenticated,
          codeJustSent: result.codeSent,
          notice: result.codeSent ? null : result.message,
          noticeIsError: !result.codeSent,
          onReturnToSignIn: widget.onReturnToSignIn,
        ),
      );
      final navigator = Navigator.of(context);
      if (widget.replaceRoute) {
        navigator.pushReplacement(route);
      } else {
        navigator.push(route);
      }
    } on Exception catch (error) {
      if (mounted) setState(() => _feedback = friendlyError(error));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) => _SignUpCard(
    top: widget.top,
    formKey: _formKey,
    nameController: _nameController,
    emailController: _emailController,
    passwordController: _passwordController,
    confirmController: _confirmController,
    passwordVisible: _passwordVisible,
    confirmVisible: _confirmVisible,
    onTogglePassword: () =>
        setState(() => _passwordVisible = !_passwordVisible),
    onToggleConfirm: () => setState(() => _confirmVisible = !_confirmVisible),
    nameValidator: _validateName,
    emailValidator: _validateEmail,
    passwordValidator: _validatePassword,
    confirmationValidator: _validateConfirmation,
    onSubmit: _submit,
    isSubmitting: _isSubmitting,
    feedback: _feedback,
    onEdit: _clearFeedback,
    onSignIn: widget.onSignIn,
  );

  /// Tapping or typing in a field hides the last sign-up message.
  void _clearFeedback() {
    if (_feedback != null) setState(() => _feedback = null);
  }
}

class _SignUpHeader extends StatelessWidget {
  const _SignUpHeader({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Container(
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
            child: AppBackButton(onPressed: onBack, tooltip: 'Back to Sign In'),
          ),
          const Align(
            alignment: Alignment(0, 0.05),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                BrandMark(compact: true, emblem: true),
                SizedBox(height: 14),
                WordReveal(
                  'Create your account',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Join your creative universe',
                  style: TextStyle(color: Color(0xFFD9D3E6), fontSize: 14),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _SignUpCard extends StatelessWidget {
  const _SignUpCard({
    required this.top,
    required this.formKey,
    required this.nameController,
    required this.emailController,
    required this.passwordController,
    required this.confirmController,
    required this.passwordVisible,
    required this.confirmVisible,
    required this.onTogglePassword,
    required this.onToggleConfirm,
    required this.nameValidator,
    required this.emailValidator,
    required this.passwordValidator,
    required this.confirmationValidator,
    required this.onSubmit,
    required this.isSubmitting,
    required this.feedback,
    required this.onEdit,
    required this.onSignIn,
  });

  final Widget? top;
  final GlobalKey<FormState> formKey;
  final TextEditingController nameController;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final TextEditingController confirmController;
  final bool passwordVisible;
  final bool confirmVisible;
  final VoidCallback onTogglePassword;
  final VoidCallback onToggleConfirm;
  final String? Function(String?) nameValidator;
  final String? Function(String?) emailValidator;
  final String? Function(String?) passwordValidator;
  final String? Function(String?) confirmationValidator;
  final VoidCallback onSubmit;
  final bool isSubmitting;
  final String? feedback;
  final VoidCallback onEdit;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    // Runs to the bottom of the screen, under the home bar.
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
          top ??
              Text(
                'Sign up',
                style: TextStyle(
                  color: context.colors.text,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
          SizedBox(height: top == null ? 16 : 20),
          AuthField(
            onEdit: onEdit,
            controller: nameController,
            hintText: 'Full name',
            prefixIcon: AppIcons.profileOutline,
            validator: nameValidator,
          ),
          const SizedBox(height: 12),
          AuthField(
            onEdit: onEdit,
            controller: emailController,
            hintText: 'Email address',
            prefixIcon: AppIcons.emailOutline,
            keyboardType: TextInputType.emailAddress,
            validator: emailValidator,
          ),
          const SizedBox(height: 12),
          AuthField(
            onEdit: onEdit,
            controller: passwordController,
            hintText: 'Password',
            prefixIcon: AppIcons.lockOutline,
            obscureText: !passwordVisible,
            onToggleVisibility: onTogglePassword,
            validator: passwordValidator,
          ),
          PasswordStrengthIndicator(controller: passwordController),
          const SizedBox(height: 12),
          AuthField(
            onEdit: onEdit,
            controller: confirmController,
            hintText: 'Confirm password',
            prefixIcon: AppIcons.lockOutline,
            obscureText: !confirmVisible,
            onToggleVisibility: onToggleConfirm,
            validator: confirmationValidator,
          ),
          AnimatedBuilder(
            animation: Listenable.merge([
              passwordController,
              confirmController,
            ]),
            builder: (context, _) {
              final mismatch =
                  confirmController.text.isNotEmpty &&
                  confirmController.text != passwordController.text;
              return mismatch
                  ? Padding(
                      padding: const EdgeInsets.only(top: 5, left: 4),
                      child: Text(
                        'Passwords do not match',
                        style: TextStyle(
                          color: context.colors.danger,
                          fontSize: 12,
                        ),
                      ),
                    )
                  : const SizedBox.shrink();
            },
          ),
          if (feedback != null) ...[
            const SizedBox(height: 12),
            AppAlertBanner(message: feedback!),
          ],
          const SizedBox(height: 18),
          GradientButton(
            label: isSubmitting ? 'Creating account' : 'Create Account',
            loading: isSubmitting,
            onPressed: isSubmitting ? null : onSubmit,
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: onSignIn,
              child: Text(
                'Already have an account? Sign In',
                style: TextStyle(
                  color: context.colors.accentText,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
