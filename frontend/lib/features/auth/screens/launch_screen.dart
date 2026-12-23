import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/icons/app_icons.dart';
import '../../../app/theme.dart';
import '../../../core/session/session_store.dart';
import '../../../shared/widgets/brand_mark.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../data/auth_repository.dart';
import '../models/auth_session.dart';
import 'sign_in_screen.dart';

class LaunchScreen extends StatelessWidget {
  const LaunchScreen({
    this.authRepository,
    this.sessionStore,
    this.onAuthenticated,
    super.key,
  });

  final AuthRepository? authRepository;
  final SessionStore? sessionStore;
  final ValueChanged<AuthSession>? onAuthenticated;

  void _openSignIn(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SignInScreen(
          authRepository: authRepository,
          sessionStore: sessionStore,
          onAuthenticated: onAuthenticated,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // White status bar icons over the dark page.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF302075),
                ClicksoneColors.background,
                Color(0xFF110E20),
              ],
              stops: [0, 0.42, 1],
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              const _AmbientGlow(
                alignment: Alignment(-0.7, -0.1),
                color: Color(0xFF4E2BB7),
                size: 180,
              ),
              const _AmbientGlow(
                alignment: Alignment(0.8, 0.65),
                color: Color(0xFF9A383B),
                size: 150,
              ),
              const _AmbientGlow(
                alignment: Alignment(-0.35, 0.9),
                color: Color(0xFF1C7771),
                size: 135,
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(36, 24, 36, 20),
                  child: Column(
                    children: [
                      const Spacer(flex: 4),
                      const BrandMark(emblem: true),
                      const SizedBox(height: 24),
                      const ClicksoneWordmark(),
                      const Spacer(flex: 5),
                      GradientButton(
                        label: 'Get Started',
                        icon: AppIcons.forward,
                        radius: 30,
                        onPressed: () => _openSignIn(context),
                      ),
                      const SizedBox(height: 12),
                      TextButton(
                        onPressed: () => _openSignIn(context),
                        child: const Text(
                          'Already have an account? Sign in',
                          style: TextStyle(
                            color: Color(0xFFB3ADC4),
                            fontSize: 14,
                          ),
                        ),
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
}

class _AmbientGlow extends StatelessWidget {
  const _AmbientGlow({
    required this.alignment,
    required this.color,
    required this.size,
  });

  final Alignment alignment;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withValues(alpha: 0.55),
          ),
        ),
      ),
    );
  }
}
