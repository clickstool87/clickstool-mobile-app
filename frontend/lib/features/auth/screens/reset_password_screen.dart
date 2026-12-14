import 'package:flutter/material.dart';

import '../../../core/icons/app_icons.dart';
import '../../../app/theme.dart';
import '../../../shared/widgets/auth_field.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../data/auth_repository.dart';

class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({
    required this.email,
    required this.authRepository,
    super.key,
  });

  final String email;
  final AuthRepository authRepository;

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _token = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;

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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password updated successfully.')),
      );
      Navigator.of(context).popUntil((route) => route.isFirst);
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ClicksoneColors.background,
    appBar: AppBar(title: const Text('Reset Password')),
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Reset request for ${widget.email}',
              style: const TextStyle(color: ClicksoneColors.mutedText),
            ),
            const SizedBox(height: 20),
            AuthField(
              controller: _token,
              hintText: 'Reset token',
              prefixIcon: AppIcons.key,
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Reset token is required'
                  : null,
            ),
            const SizedBox(height: 12),
            AuthField(
              controller: _password,
              hintText: 'New password',
              prefixIcon: AppIcons.lockOutline,
              obscureText: true,
              validator: (value) => value == null || value.length < 8
                  ? 'Use at least 8 characters'
                  : null,
            ),
            const SizedBox(height: 12),
            AuthField(
              controller: _confirm,
              hintText: 'Confirm password',
              prefixIcon: AppIcons.lockOutline,
              obscureText: true,
              validator: (value) =>
                  value != _password.text ? 'Passwords do not match' : null,
            ),
            const SizedBox(height: 20),
            GradientButton(
              label: _busy ? 'Updating...' : 'Update Password',
              onPressed: _busy ? null : _submit,
            ),
          ],
        ),
      ),
    ),
  );
}
