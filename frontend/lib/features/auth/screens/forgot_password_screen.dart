import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/icons/app_icons.dart';
import '../../../shared/widgets/app_alert.dart';
import '../../../shared/widgets/auth_field.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../data/auth_repository.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({this.authRepository, super.key});

  final AuthRepository? authRepository;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  bool _isSubmitting = false;
  bool _requestSent = false;

  @override
  void dispose() {
    _emailController.dispose();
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

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (widget.authRepository == null) {
      _showMessage(
        'Reset email delivery is pending backend integration.',
        tone: AlertTone.info,
      );
      return;
    }
    setState(() => _isSubmitting = true);
    try {
      await widget.authRepository!.requestPasswordReset(
        _emailController.text.trim(),
      );
      if (mounted) setState(() => _requestSent = true);
    } on Exception catch (error) {
      if (mounted) _showMessage(friendlyError(error));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showMessage(String message, {AlertTone tone = AlertTone.error}) =>
      showAppAlert(context, message, tone: tone);

  void _backToSignIn() => Navigator.of(context).maybePop();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.isDark
          ? context.colors.background
          : const Color(0xFFF8F7FF),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Column(
                children: [
                  _ForgotHeader(onBack: _backToSignIn),
                  _ForgotForm(
                    formKey: _formKey,
                    emailController: _emailController,
                    emailValidator: _validateEmail,
                    isSubmitting: _isSubmitting,
                    requestSent: _requestSent,
                    onSubmit: _submit,
                    onBack: _backToSignIn,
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

class _ForgotHeader extends StatelessWidget {
  const _ForgotHeader({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    height: 150,
    padding: const EdgeInsets.fromLTRB(16, 9, 20, 16),
    decoration: ClicksoneColors.headerDecoration,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconButton(
          onPressed: onBack,
          tooltip: 'Back to Sign In',
          style: IconButton.styleFrom(
            backgroundColor: Colors.white.withValues(alpha: 0.12),
            foregroundColor: Colors.white,
          ),
          icon: const Icon(AppIcons.back, size: 18),
        ),
        const Spacer(),
        const Text(
          'Forgot Password',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 3),
        const Text(
          "We'll send a reset link to your email",
          style: TextStyle(color: Color(0xFFD2CBE3), fontSize: 10),
        ),
      ],
    ),
  );
}

class _ForgotForm extends StatelessWidget {
  const _ForgotForm({
    required this.formKey,
    required this.emailController,
    required this.emailValidator,
    required this.isSubmitting,
    required this.requestSent,
    required this.onSubmit,
    required this.onBack,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController emailController;
  final String? Function(String?) emailValidator;
  final bool isSubmitting;
  final bool requestSent;
  final VoidCallback onSubmit;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(22, 16, 22, 30),
    child: Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: context.colors.isDark
                    ? context.colors.primarySoft
                    : const Color(0xFFE2D5FF),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                AppIcons.key,
                color: Color(0xFFFFC400),
                size: 52,
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Enter your email address',
            style: TextStyle(
              color: context.colors.text,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            "We'll send a secure link to reset your password.",
            style: TextStyle(color: context.colors.mutedText, fontSize: 10),
          ),
          const SizedBox(height: 20),
          AuthField(
            controller: emailController,
            hintText: 'Enter email address',
            prefixIcon: AppIcons.emailOutline,
            keyboardType: TextInputType.emailAddress,
            validator: emailValidator,
          ),
          if (requestSent) ...[
            const SizedBox(height: 12),
            Text(
              'If an account matches, a reset link has been sent.',
              style: TextStyle(
                color: context.colors.isDark
                    ? context.colors.success
                    : const Color(0xFF247A58),
                fontSize: 10,
              ),
            ),
          ],
          const SizedBox(height: 14),
          GradientButton(
            label: isSubmitting ? 'Sending' : 'Send Reset Link',
            icon: AppIcons.forward,
            loading: isSubmitting,
            onPressed: isSubmitting ? null : onSubmit,
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: onBack,
              child: Text(
                '← Back to Sign In',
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
