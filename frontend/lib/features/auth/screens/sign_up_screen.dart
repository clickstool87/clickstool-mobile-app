import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/session/session_store.dart';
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
    super.key,
  });

  final AuthRepository? authRepository;
  final SessionStore? sessionStore;
  final ValueChanged<AuthSession>? onAuthenticated;

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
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
      _showFeedback('Sign up is ready for backend integration.');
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
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => VerifyEmailScreen(
            // The code goes to the address the account was registered with.
            email: result.user.email,
            authRepository: widget.authRepository!,
            sessionStore: widget.sessionStore,
            onAuthenticated: widget.onAuthenticated,
            codeJustSent: result.codeSent,
            notice: result.codeSent ? null : result.message,
            noticeIsError: !result.codeSent,
          ),
        ),
      );
    } on Exception catch (error) {
      if (mounted) _showFeedback(error.toString());
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showFeedback(String message) {
    setState(() => _feedback = message);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _returnToSignIn() {
    Navigator.of(context).pushReplacement(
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
    return Scaffold(
      backgroundColor: ClicksoneColors.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.only(bottom: 24),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: constraints.maxHeight - 24,
              ),
              child: Column(
                children: [
                  _SignUpHeader(onBack: _returnToSignIn),
                  _SignUpCard(
                    formKey: _formKey,
                    nameController: _nameController,
                    emailController: _emailController,
                    passwordController: _passwordController,
                    confirmController: _confirmController,
                    passwordVisible: _passwordVisible,
                    confirmVisible: _confirmVisible,
                    onTogglePassword: () =>
                        setState(() => _passwordVisible = !_passwordVisible),
                    onToggleConfirm: () =>
                        setState(() => _confirmVisible = !_confirmVisible),
                    nameValidator: _validateName,
                    emailValidator: _validateEmail,
                    passwordValidator: _validatePassword,
                    confirmationValidator: _validateConfirmation,
                    onSubmit: _submit,
                    isSubmitting: _isSubmitting,
                    feedback: _feedback,
                    onSignIn: _returnToSignIn,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SignUpHeader extends StatelessWidget {
  const _SignUpHeader({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Container(
    decoration: ClicksoneColors.headerDecoration,
    child: SizedBox(
      height: 190,
      child: Stack(
        children: [
          Positioned(
            top: 4,
            left: 8,
            child: IconButton(
              onPressed: onBack,
              tooltip: 'Back to Sign In',
              icon: const Icon(AppIcons.back, color: Colors.white),
            ),
          ),
          const Align(
            alignment: Alignment(0, -0.2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                BrandMark(compact: true),
                SizedBox(height: 14),
                Text(
                  'Create your account',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Join your creative universe',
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

class _SignUpCard extends StatelessWidget {
  const _SignUpCard({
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
    required this.onSignIn,
  });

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
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(22, 22, 22, 28),
    decoration: BoxDecoration(
      color: context.colors.surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
    ),
    child: Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Sign up',
            style: TextStyle(
              color: context.colors.text,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          AuthField(
            controller: nameController,
            hintText: 'Full name',
            prefixIcon: AppIcons.profileOutline,
            validator: nameValidator,
          ),
          const SizedBox(height: 10),
          AuthField(
            controller: emailController,
            hintText: 'Email address',
            prefixIcon: AppIcons.emailOutline,
            keyboardType: TextInputType.emailAddress,
            validator: emailValidator,
          ),
          const SizedBox(height: 10),
          AuthField(
            controller: passwordController,
            hintText: 'Password',
            prefixIcon: AppIcons.lockOutline,
            obscureText: !passwordVisible,
            onToggleVisibility: onTogglePassword,
            validator: passwordValidator,
          ),
          PasswordStrengthIndicator(controller: passwordController),
          const SizedBox(height: 10),
          AuthField(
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
                  ? const Padding(
                      padding: EdgeInsets.only(top: 5, left: 4),
                      child: Text(
                        'Passwords do not match',
                        style: TextStyle(
                          color: Color(0xFFB42318),
                          fontSize: 10,
                        ),
                      ),
                    )
                  : const SizedBox.shrink();
            },
          ),
          if (feedback != null) ...[
            const SizedBox(height: 10),
            Text(
              feedback!,
              style: TextStyle(
                color: (context.colors.isDark
                    ? context.colors.danger
                    : const Color(0xFFB42318)),
                fontSize: 10,
              ),
            ),
          ],
          const SizedBox(height: 16),
          GradientButton(
            label: isSubmitting ? 'Creating account...' : 'Create Account',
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
                  fontSize: 10,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
