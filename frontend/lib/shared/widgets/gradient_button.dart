import 'package:flutter/material.dart';

import '../../app/theme.dart';
import 'loading_dots.dart';
import 'press_feedback.dart';

class GradientButton extends StatelessWidget {
  const GradientButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.expanded = true,
    this.loading = false,
    this.radius = 14,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expanded;

  /// Shows bouncing dots after [label] and ignores taps, e.g.
  /// label 'Signing in' with loading: true.
  final bool loading;

  /// Corner radius: 16 for form buttons, 30 for the pill on the launch page.
  final double radius;

  @override
  Widget build(BuildContext context) {
    final button = DecoratedBox(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF6732FF), Color(0xFF762BFF)],
        ),
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: ClicksoneColors.purple.withValues(alpha: 0.25),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: loading ? null : withTapHaptic(onPressed),
          borderRadius: BorderRadius.circular(radius),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 22),
            // On a very narrow phone the label shrinks a little instead of
            // running past the button's edge.
            child: Center(
              widthFactor: expanded ? null : 1,
              heightFactor: 1,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (loading) ...[
                      const SizedBox(width: 8),
                      LoadingDots(
                        color: Colors.white,
                        size: 6,
                        semanticLabel: label,
                      ),
                    ] else if (icon != null) ...[
                      const SizedBox(width: 6),
                      Icon(icon, color: Colors.white, size: 18),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final pressable = PressScale(
      enabled: !loading && onPressed != null,
      child: button,
    );
    return expanded
        ? SizedBox(width: double.infinity, child: pressable)
        : pressable;
  }
}
