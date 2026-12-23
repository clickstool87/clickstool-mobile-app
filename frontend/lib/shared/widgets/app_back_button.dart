import 'package:flutter/material.dart';

import '../../core/icons/app_icons.dart';
import 'press_feedback.dart';

/// The one back button used on every dark or purple header: a white arrow in
/// a soft rounded square (Figma: Forgot Password).
class AppBackButton extends StatelessWidget {
  const AppBackButton({this.onPressed, this.tooltip = 'Back', super.key});

  /// Defaults to closing the current page.
  final VoidCallback? onPressed;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: PressScale(
        pressedScale: 0.92,
        child: Material(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: withSelectHaptic(
              onPressed ?? () => Navigator.of(context).maybePop(),
            ),
            child: const SizedBox(
              width: 40,
              height: 40,
              child: Icon(AppIcons.back, color: Colors.white, size: 20),
            ),
          ),
        ),
      ),
    );
  }
}
