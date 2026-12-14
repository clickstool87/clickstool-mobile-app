import 'package:flutter/material.dart';

import 'app_themes.dart';
import 'theme_controller.dart';

/// Makes the [ThemeController] reachable from any screen and rebuilds the
/// widgets that read it when the mode changes.
class ThemeScope extends InheritedNotifier<ThemeController> {
  const ThemeScope({
    required ThemeController controller,
    required super.child,
    super.key,
  }) : super(notifier: controller);

  static ThemeController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<ThemeScope>();
    assert(scope != null, 'No ThemeScope above this widget. See DARK_MODE.md.');
    return scope!.notifier!;
  }

  static ThemeController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ThemeScope>()?.notifier;
}

/// The one-line way to give the app dark mode: replaces `MaterialApp`.
///
/// ```dart
/// return ThemedApp(
///   controller: themeController,
///   builder: (theme, darkTheme, mode) => MaterialApp(
///     theme: theme,
///     darkTheme: darkTheme,
///     themeMode: mode,
///     home: const LaunchScreen(),
///   ),
/// );
/// ```
class ThemedApp extends StatelessWidget {
  const ThemedApp({required this.controller, required this.builder, super.key});

  final ThemeController controller;
  final Widget Function(ThemeData theme, ThemeData darkTheme, ThemeMode mode)
  builder;

  @override
  Widget build(BuildContext context) {
    return ThemeScope(
      controller: controller,
      child: ValueListenableBuilder<ThemeMode>(
        valueListenable: controller,
        builder: (context, mode, _) =>
            builder(AppThemes.light, AppThemes.dark, mode),
      ),
    );
  }
}
