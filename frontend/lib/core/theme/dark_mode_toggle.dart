import 'package:flutter/material.dart';

import '../icons/app_icons.dart';
import 'app_colors.dart';
import 'theme_scope.dart';
import '../../shared/widgets/press_feedback.dart';

/// A plain switch: on = dark mode. Drop it anywhere, e.g. in a header.
class DarkModeSwitch extends StatelessWidget {
  const DarkModeSwitch({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = ThemeScope.of(context);
    return Switch.adaptive(
      key: const ValueKey('dark-mode-switch'),
      value: controller.isDark(context),
      onChanged: (dark) =>
          controller.setMode(dark ? ThemeMode.dark : ThemeMode.light),
    );
  }
}

/// A settings row: moon icon, "Dark Mode" and a switch. Made for the
/// Settings or Profile screen.
class DarkModeTile extends StatelessWidget {
  const DarkModeTile({this.title = 'Dark Mode', super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final controller = ThemeScope.of(context);
    final dark = controller.isDark(context);
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: colors.edgeSide,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          selectHaptic();
          controller.toggle(context);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: colors.primarySoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                // Sun turns into moon (and back) with a quarter turn.
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 320),
                  transitionBuilder: (child, animation) => RotationTransition(
                    turns: Tween(begin: -0.25, end: 0.0).animate(animation),
                    child: FadeTransition(opacity: animation, child: child),
                  ),
                  child: Icon(
                    dark ? AppIcons.darkMode : AppIcons.lightMode,
                    key: ValueKey(dark),
                    color: colors.primary,
                    size: 22,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: colors.text,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const DarkModeSwitch(),
            ],
          ),
        ),
      ),
    );
  }
}

/// Three-way picker: follow the phone, light or dark.
class ThemeModePicker extends StatelessWidget {
  const ThemeModePicker({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = ThemeScope.of(context);
    return SegmentedButton<ThemeMode>(
      key: const ValueKey('theme-mode-picker'),
      showSelectedIcon: false,
      segments: const [
        ButtonSegment(
          value: ThemeMode.system,
          icon: Icon(AppIcons.systemMode),
          label: Text('System'),
        ),
        ButtonSegment(
          value: ThemeMode.light,
          icon: Icon(AppIcons.lightMode),
          label: Text('Light'),
        ),
        ButtonSegment(
          value: ThemeMode.dark,
          icon: Icon(AppIcons.darkMode),
          label: Text('Dark'),
        ),
      ],
      selected: {controller.mode},
      onSelectionChanged: (modes) => controller.setMode(modes.first),
    );
  }
}
