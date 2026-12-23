import 'dart:async';

import 'package:flutter/material.dart';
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
import 'sign_in_screen.dart';
import '../../../shared/widgets/loading_dots.dart';
import '../../../shared/widgets/success_check.dart';

/// Asks for the 6-digit code emailed after Sign Up, then returns to Sign In
/// with the email filled in.
class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({
    required this.email,
    required this.authRepository,
    this.sessionStore,
    this.onAuthenticated,
    this.notice,
    this.codeJustSent = true,
    this.noticeIsError = false,
    this.onReturnToSignIn,
    super.key,
  });

  /// Set when Sign In opened this screen: going back pops to that Sign In
  /// (with the email filled and [message] shown) instead of stacking a new one.
  final void Function(String email, String? message)? onReturnToSignIn;

  /// Shows [notice] in the error colour, e.g. when the code email failed.
  final bool noticeIsError;

  final String email;
  final AuthRepository authRepository;
  final SessionStore? sessionStore;
  final ValueChanged<AuthSession>? onAuthenticated;

  /// Shown under the code field when the screen opens.
  final String? notice;

  /// True right after a code was emailed, so Resend waits out the cooldown.
  final bool codeJustSent;

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen>
    with WidgetsBindingObserver {
  /// Firebase verifies by link: no code to type.
  bool get _byLink => widget.authRepository is VerifiesByLink;

  static const _resendCooldown = 60;

  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  bool _verifying = false;
  bool _resending = false;
  String? _feedback;
  bool _feedbackIsError = false;
  int _resendIn = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _feedback = widget.notice;
    _feedbackIsError = widget.noticeIsError;
    if (widget.codeJustSent) _startCooldown();
    if (_byLink) {
      // Notices the opened link by itself: every few seconds, and as soon as
      // the person comes back to the app from their email.
      WidgetsBinding.instance.addObserver(this);
      _linkCheck = Timer.periodic(
        const Duration(seconds: 4),
        (_) => _checkLink(),
      );
    }
  }

  Timer? _linkCheck;
  bool _checking = false;
  bool _done = false;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkLink();
  }

  /// Signs in and opens the app once the email is verified. [loud] shows a
  /// message when it is not verified yet (the button), quiet otherwise.
  Future<void> _checkLink({bool loud = false}) async {
    final repository = widget.authRepository;
    if (_checking || _done || repository is! VerifiesByLink) return;
    _checking = true;
    try {
      final session = await (repository as VerifiesByLink).sessionIfVerified();
      if (!mounted) return;
      if (session == null) {
        if (loud) {
          _show(
            'Not verified yet. Open the link we sent to ${widget.email}, '
            'then come back here.',
            error: true,
          );
        }
        return;
      }
      _done = true;
      _linkCheck?.cancel();
      await widget.sessionStore?.saveToken(session.accessToken);
      if (!mounted) return;
      await showSuccess(
        context,
        title: 'Email verified',
        message: 'Welcome to Clicksone.',
      );
      if (!mounted) return;
      final onAuthenticated = widget.onAuthenticated;
      if (onAuthenticated == null) {
        _returnToSignIn('Email verified. You can now sign in.');
        return;
      }
      Navigator.of(context).popUntil((route) => route.isFirst);
      onAuthenticated(session);
    } on Exception catch (error) {
      if (loud && mounted) _show(friendlyError(error), error: true);
    } finally {
      _checking = false;
    }
  }

  @override
  void dispose() {
    // Left without verifying: the sign-up is cancelled and the email is
    // not kept, so it can be used to sign up again.
    final repository = widget.authRepository;
    if (!_done && repository is VerifiesByLink) {
      (repository as VerifiesByLink).discardUnverified();
    }
    _linkCheck?.cancel();
    if (_byLink) WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _codeController.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _resendIn = _resendCooldown);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();
      setState(() => _resendIn -= 1);
      if (_resendIn <= 0) timer.cancel();
    });
  }

  String? _validateCode(String? value) {
    final code = value?.trim() ?? '';
    if (code.isEmpty) return 'Verification code is required';
    if (!RegExp(r'^\d{6}$').hasMatch(code)) return 'Enter the 6-digit code';
    return null;
  }

  void _show(String message, {required bool error}) {
    setState(() {
      _feedback = message;
      _feedbackIsError = error;
    });
  }

  Future<void> _verify() async {
    if (_byLink) {
      setState(() => _verifying = true);
      await _checkLink(loud: true);
      if (mounted) setState(() => _verifying = false);
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    if (!_byLink && !(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _verifying = true;
      _feedback = null;
    });
    try {
      final message = await widget.authRepository.verifyEmail(
        widget.email,
        _codeController.text.trim(),
      );
      if (!mounted) return;
      await showSuccess(
        context,
        title: 'Email verified',
        message: 'You can now sign in.',
      );
      if (!mounted) return;
      _returnToSignIn(message);
    } on Exception catch (error) {
      if (mounted) _show(friendlyError(error), error: true);
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  Future<void> _resend() async {
    setState(() => _resending = true);
    try {
      await widget.authRepository.resendVerificationCode(widget.email);
      if (!mounted) return;
      _codeController.clear();
      _startCooldown();
      _show(
        _byLink
            ? 'A new link has been sent to ${widget.email}.'
            : 'A new code has been sent to ${widget.email}.',
        error: false,
      );
    } on Exception catch (error) {
      if (mounted) _show(friendlyError(error), error: true);
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  void _returnToSignIn([String? message]) {
    final navigator = Navigator.of(context);
    final back = widget.onReturnToSignIn;
    if (back != null && navigator.canPop()) {
      navigator.pop();
      back(widget.email, message);
      return;
    }
    navigator.pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => SignInScreen(
          authRepository: widget.authRepository,
          sessionStore: widget.sessionStore,
          onAuthenticated: widget.onAuthenticated,
          initialEmail: widget.email,
          confirmationMessage: message,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final what = _byLink ? 'link' : 'code';
    final resendLabel = _resending
        ? 'Sending $what'
        : _resendIn > 0
        ? 'Resend $what in ${_resendIn}s'
        : 'Resend $what';
    // White status bar icons over the dark header.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: ClicksoneColors.background,
        // The header runs up under the status bar and the white card runs
        // down to the bottom edge; each adds that inset itself.
        body: CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Column(
                children: [
                  _VerifyHeader(onBack: _returnToSignIn),
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      padding: EdgeInsets.fromLTRB(
                        24,
                        24,
                        24,
                        28 + MediaQuery.paddingOf(context).bottom,
                      ),
                      decoration: BoxDecoration(
                        color: context.colors.surface,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(28),
                        ),
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Verify your email',
                              style: TextStyle(
                                color: context.colors.text,
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _byLink
                                  ? 'Open the link we sent to'
                                  : 'Enter the 6-digit code we sent to',
                              style: TextStyle(
                                color: context.colors.mutedText,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              widget.email,
                              key: const ValueKey('verify-email-address'),
                              style: TextStyle(
                                color: context.colors.accentText,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (_byLink) ...[
                              const SizedBox(height: 10),
                              Text(
                                'Then come back and tap I have verified. '
                                'Check your spam folder if you do not see it. '
                                'If you leave this page before verifying, '
                                'the sign-up is cancelled.',
                                style: TextStyle(
                                  color: context.colors.mutedText,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                            const SizedBox(height: 18),
                            if (!_byLink)
                              AuthField(
                                onEdit: () {
                                  // A wrong-code message goes once they edit.
                                  if (_feedback != null && _feedbackIsError) {
                                    setState(() => _feedback = null);
                                  }
                                },
                                controller: _codeController,
                                hintText: '6-digit code',
                                prefixIcon: AppIcons.code,
                                keyboardType: TextInputType.number,
                                validator: _validateCode,
                              ),
                            if (_feedback != null) ...[
                              SizedBox(height: _byLink ? 0 : 12),
                              AppAlertBanner(
                                message: _feedback!,
                                tone: _feedbackIsError
                                    ? AlertTone.error
                                    : AlertTone.success,
                              ),
                            ],
                            const SizedBox(height: 18),
                            GradientButton(
                              label: _verifying
                                  ? 'Checking'
                                  : _byLink
                                  ? 'I have verified'
                                  : 'Verify',
                              loading: _verifying,
                              onPressed: _verifying ? null : _verify,
                            ),
                            const SizedBox(height: 6),
                            Center(
                              child: TextButton(
                                onPressed: _resending || _resendIn > 0
                                    ? null
                                    : _resend,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      resendLabel,
                                      style: TextStyle(
                                        color: _resending || _resendIn > 0
                                            ? context.colors.mutedText
                                            : context.colors.accentText,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    if (_resending) ...[
                                      const SizedBox(width: 6),
                                      LoadingDots(
                                        size: 5,
                                        color: context.colors.mutedText,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                            Center(
                              child: TextButton.icon(
                                onPressed: _returnToSignIn,
                                style: TextButton.styleFrom(
                                  foregroundColor: context.colors.accentText,
                                ),
                                icon: const Icon(AppIcons.back, size: 18),
                                label: const Text(
                                  'Back to Sign In',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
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

class _VerifyHeader extends StatelessWidget {
  const _VerifyHeader({required this.onBack});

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
                BrandMark(compact: true),
                SizedBox(height: 14),
                Text(
                  'Check your email',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'One quick step to secure your account',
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
