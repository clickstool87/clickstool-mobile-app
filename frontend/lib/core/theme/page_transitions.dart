import 'package:flutter/material.dart';

/// One page transition for the whole app, the same on Android and iOS:
/// the new page fades in while rising a little; the page underneath eases
/// back and dims slightly. Short and calm, no bounce.
class ClicksonePageTransitionsBuilder extends PageTransitionsBuilder {
  const ClicksonePageTransitionsBuilder();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 320);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 260);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) {
      return FadeTransition(opacity: animation, child: child);
    }
    final enter = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    final behind = CurvedAnimation(
      parent: secondaryAnimation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: Tween(begin: 1.0, end: 0.85).animate(behind),
      child: ScaleTransition(
        scale: Tween(begin: 1.0, end: 0.97).animate(behind),
        child: FadeTransition(
          opacity: enter,
          child: SlideTransition(
            position: Tween(
              begin: const Offset(0, 0.025),
              end: Offset.zero,
            ).animate(enter),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Used by both themes. To go back to the platform defaults, remove
/// `pageTransitionsTheme: appPageTransitions` from AppThemes.
const appPageTransitions = PageTransitionsTheme(
  builders: {
    TargetPlatform.android: ClicksonePageTransitionsBuilder(),
    TargetPlatform.iOS: ClicksonePageTransitionsBuilder(),
  },
);
