import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/icons/app_icons.dart';
import '../../../shared/widgets/app_alert.dart';
import '../../../shared/widgets/auth_field.dart';
import '../../../shared/widgets/auth_page_header.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../data/auth_repository.dart';
import '../validation/password_validator.dart';
import '../widgets/password_strength_indicator.dart';
import '../../../shared/widgets/success_check.dart';

class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({
    required this.email,
    required this.authRepository,
    this.initialToken,
    super.key,
  });

  final String email;
  final AuthRepository authRepository;
  final String? initialToken;

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _token = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  bool _passwordVisible = false;
  bool _confirmVisible = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialToken != null) _token.text = widget.initialToken!;
  }

  @override
  void dispose() {
    _token.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _busy = true);
    try {
      await widget.authRepository.confirmPasswordReset(
        _token.text.trim(),
        _password.text,
      );
      if (!mounted) return;
      await showSuccess(
        context,
        title: 'Password updated',
        message: 'You can now sign in with your new password.',
      );
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } on Exception catch (error) {
      if (mounted) {
        showAppAlert(context, friendlyError(error));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    // Same look as Forgot Password: dark header, light page below.
    value: SystemUiOverlayStyle.light,
    child: Scaffold(
      backgroundColor: context.colors.isDark
          ? context.colors.background
          : const Color(0xFFF8F7FF),
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          children: [
            AuthPageHeader(
              title: 'Reset Password',
              subtitle: 'Choose a new password for your account',
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                24,
                22,
                24,
                30 + MediaQuery.paddingOf(context).bottom,
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Set a new password',
                      style: TextStyle(
                        color: context.colors.text,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'For ${widget.email}',
                      style: TextStyle(
                        color: context.colors.mutedText,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 20),
                    AuthField(
                      fillColor: context.colors.surface,
                      controller: _token,
                      hintText: 'Reset token',
                      prefixIcon: AppIcons.key,
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Reset token is required'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    AuthField(
                      fillColor: context.colors.surface,
                      controller: _password,
                      hintText: 'New password',
                      prefixIcon: AppIcons.lockOutline,
                      obscureText: !_passwordVisible,
                      onToggleVisibility: () =>
                          setState(() => _passwordVisible = !_passwordVisible),
                      validator: (value) => value == null || value.isEmpty
                          ? 'Password is required'
                          : validatePasswordPolicy(value),
                    ),
                    PasswordStrengthIndicator(controller: _password),
                    const SizedBox(height: 12),
                    AuthField(
                      fillColor: context.colors.surface,
                      controller: _confirm,
                      hintText: 'Confirm password',
                      prefixIcon: AppIcons.lockOutline,
                      obscureText: !_confirmVisible,
                      onToggleVisibility: () =>
                          setState(() => _confirmVisible = !_confirmVisible),
                      validator: (value) => value != _password.text
                          ? 'Passwords do not match'
                          : null,
                    ),
                    AnimatedBuilder(
                      animation: Listenable.merge([_password, _confirm]),
                      builder: (context, _) {
                        final mismatch =
                            _confirm.text.isNotEmpty &&
                            _confirm.text != _password.text;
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
                    const SizedBox(height: 18),
                    GradientButton(
                      label: _busy ? 'Updating' : 'Update Password',
                      loading: _busy,
                      onPressed: _busy ? null : _submit,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
