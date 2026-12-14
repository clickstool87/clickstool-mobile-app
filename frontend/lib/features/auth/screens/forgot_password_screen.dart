import 'package:flutter/material.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';

import '../../../app/theme.dart';
import '../../../shared/widgets/auth_field.dart';
import '../../../shared/widgets/brand_mark.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../data/auth_repository.dart';
import 'reset_password_screen.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({this.authRepository, super.key});

  final AuthRepository? authRepository;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();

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
    if (widget.authRepository != null) {
      try {
        await widget.authRepository!.requestPasswordReset(
          _emailController.text.trim(),
        );
        if (!mounted) return;
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ResetPasswordScreen(
              email: _emailController.text.trim(),
              authRepository: widget.authRepository!,
            ),
          ),
        );
      } on Exception catch (error) {
        if (mounted) _showMessage(error.toString());
      }
      return;
    }
    _showMessage('Reset email delivery is pending backend integration.');
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _backToSignIn() {
    Navigator.of(context).maybePop();
  }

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
                    _ForgotPasswordHeader(onBack: _backToSignIn),
                    _ForgotPasswordCard(
                      formKey: _formKey,
                      emailController: _emailController,
                      emailValidator: _validateEmail,
                      onSubmit: _submit,
                      onBack: _backToSignIn,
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

class _ForgotPasswordHeader extends StatelessWidget {
  const _ForgotPasswordHeader({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 205,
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
            alignment: Alignment(0, -0.24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                BrandMark(compact: true),
                SizedBox(height: 14),
                Text(
                  'Forgot Password?',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Enter your email and we will help you reset it.',
                  style: TextStyle(color: Color(0xFFC5BFD2), fontSize: 10),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ForgotPasswordCard extends StatelessWidget {
  const _ForgotPasswordCard({
    required this.formKey,
    required this.emailController,
    required this.emailValidator,
    required this.onSubmit,
    required this.onBack,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController emailController;
  final String? Function(String?) emailValidator;
  final VoidCallback onSubmit;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(22, 26, 22, 30),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Reset your password',
              style: TextStyle(
                color: context.colors.text,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              'We will send a reset link to the email connected to your account.',
              style: TextStyle(color: context.colors.mutedText, fontSize: 11),
            ),
            const SizedBox(height: 20),
            AuthField(
              controller: emailController,
              hintText: 'Email address',
              prefixIcon: AppIcons.emailOutline,
              keyboardType: TextInputType.emailAddress,
              validator: emailValidator,
            ),
            const SizedBox(height: 16),
            GradientButton(label: 'Send Reset Link', onPressed: onSubmit),
            const SizedBox(height: 12),
            Center(
              child: TextButton(
                onPressed: onBack,
                child: const Text(
                  'Back to Sign In',
                  style: TextStyle(color: ClicksoneColors.purple, fontSize: 11),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: Text(
                'Email delivery is pending backend integration.',
                textAlign: TextAlign.center,
                style: TextStyle(color: context.colors.mutedText, fontSize: 9),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
