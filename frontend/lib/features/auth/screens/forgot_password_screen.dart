import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/icons/app_icons.dart';
import '../../../shared/widgets/app_alert.dart';
import '../../../shared/widgets/auth_field.dart';
import '../../../shared/widgets/auth_page_header.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/success_check.dart';
import '../data/auth_repository.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({
    this.authRepository,
    this.changePassword = false,
    super.key,
  });

  final AuthRepository? authRepository;

  /// Opened from Settings: the same page, worded as Change Password.
  final bool changePassword;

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
      if (!mounted) return;
      setState(() => _requestSent = true);
      await showSuccess(
        context,
        title: 'Check your email',
        message: 'If an account matches, we sent you a link.',
      );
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
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: context.colors.isDark
            ? context.colors.background
            : const Color(0xFFF8F7FF),
        // The header runs up under the status bar; it adds that height itself.
        body: SafeArea(
          top: false,
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Column(
                  children: [
                    AuthPageHeader(
                      title: widget.changePassword
                          ? 'Change Password'
                          : 'Forgot Password',
                      subtitle: widget.changePassword
                          ? "We'll email you a link to set a new one"
                          : "We'll send a reset link to your email",
                      onBack: _backToSignIn,
                      backTooltip: widget.changePassword
                          ? 'Back to Settings'
                          : 'Back to Sign In',
                    ),
                    _ForgotForm(
                      formKey: _formKey,
                      emailController: _emailController,
                      emailValidator: _validateEmail,
                      isSubmitting: _isSubmitting,
                      requestSent: _requestSent,
                      onSubmit: _submit,
                      onBack: _backToSignIn,
                      changePassword: widget.changePassword,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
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
    required this.changePassword,
  });

  final bool changePassword;
  final GlobalKey<FormState> formKey;
  final TextEditingController emailController;
  final String? Function(String?) emailValidator;
  final bool isSubmitting;
  final bool requestSent;
  final VoidCallback onSubmit;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 22, 24, 24),
    child: Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 108,
              height: 108,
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
          const SizedBox(height: 20),
          Text(
            changePassword
                ? 'Enter your account email'
                : 'Enter your email address',
            style: TextStyle(
              color: context.colors.text,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            changePassword
                ? "We'll send a secure link to set a new password."
                : "We'll send a secure link to reset your password.",
            style: TextStyle(color: context.colors.mutedText, fontSize: 14),
          ),
          const SizedBox(height: 20),
          AuthField(
            fillColor: context.colors.surface,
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
                fontSize: 13,
              ),
            ),
          ],
          const SizedBox(height: 16),
          GradientButton(
            label: isSubmitting ? 'Sending' : 'Send Reset Link',
            icon: AppIcons.forward,
            loading: isSubmitting,
            onPressed: isSubmitting ? null : onSubmit,
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton.icon(
              onPressed: onBack,
              style: TextButton.styleFrom(
                foregroundColor: context.colors.accentText,
              ),
              icon: const Icon(AppIcons.back, size: 18),
              label: Text(
                changePassword ? 'Back to Settings' : 'Back to Sign In',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
