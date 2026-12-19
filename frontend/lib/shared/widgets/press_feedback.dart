import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// How a button feels when pressed: a slight press-in and a light haptic,
/// like a physical button. Kept subtle on purpose (3% smaller, ~100 ms).

/// Light tap for main actions (Sign In, Order Now, Send).
void tapHaptic() => HapticFeedback.lightImpact();

/// The lightest tick for choosing (tabs, back, toggles, list rows).
void selectHaptic() => HapticFeedback.selectionClick();

/// Runs [action] after a light haptic; null stays null (disabled button).
VoidCallback? withTapHaptic(VoidCallback? action) => action == null
    ? null
    : () {
        tapHaptic();
        action();
      };

/// Runs [action] after a selection haptic; null stays null.
VoidCallback? withSelectHaptic(VoidCallback? action) => action == null
    ? null
    : () {
        selectHaptic();
        action();
      };

/// Shrinks [child] a little while a finger is on it and springs back on
/// release. It only listens to the pointer, so the button inside still
/// handles the tap itself.
class PressScale extends StatefulWidget {
  const PressScale({
    required this.child,
    this.enabled = true,
    this.pressedScale = 0.97,
    super.key,
  });

  final Widget child;
  final bool enabled;
  final double pressedScale;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  void _set(bool down) {
    if (!widget.enabled || _down == down) return;
    setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down && !reduceMotion ? widget.pressedScale : 1,
        duration: Duration(milliseconds: _down ? 90 : 160),
        curve: _down ? Curves.easeOut : Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}
