import 'package:flutter/material.dart';

import '../../core/icons/app_icons.dart';
import '../../core/theme/app_colors.dart';
import 'keyboard.dart';

/// Text field for the sign-in, sign-up and password screens (Figma sizes).
class AuthField extends StatelessWidget {
  const AuthField({
    required this.controller,
    required this.hintText,
    required this.validator,
    this.keyboardType,
    this.obscureText = false,
    this.onToggleVisibility,
    this.prefixIcon,
    this.fillColor,
    super.key,
  });

  final TextEditingController controller;
  final String hintText;
  final String? Function(String?) validator;
  final TextInputType? keyboardType;
  final bool obscureText;
  final VoidCallback? onToggleVisibility;
  final IconData? prefixIcon;

  /// Defaults to the soft lavender field colour; Forgot Password uses white.
  final Color? fillColor;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    OutlineInputBorder border(Color color, [double width = 1.2]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: color, width: width),
        );
    // A soft purple glow around the field while it is being typed in.
    return _FocusGlow(
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        obscureText: obscureText,
        validator: validator,
        onTapOutside: dismissKeyboard,
        textInputAction: obscureText
            ? TextInputAction.done
            : TextInputAction.next,
        style: TextStyle(fontSize: 14, color: c.text),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: TextStyle(color: c.mutedText, fontSize: 14),
          errorStyle: TextStyle(color: c.danger, fontSize: 12),
          filled: true,
          fillColor: fillColor ?? c.field,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 15,
          ),
          border: border(c.border),
          enabledBorder: border(c.border),
          focusedBorder: border(c.primary, 1.5),
          errorBorder: border(c.danger),
          focusedErrorBorder: border(c.danger, 1.5),
          prefixIcon: prefixIcon == null
              ? null
              : Icon(prefixIcon, size: 19, color: c.mutedText),
          suffixIcon: onToggleVisibility == null
              ? null
              : IconButton(
                  tooltip: obscureText ? 'Show password' : 'Hide password',
                  onPressed: onToggleVisibility,
                  icon: Icon(
                    obscureText ? AppIcons.hide : AppIcons.show,
                    size: 19,
                    color: c.mutedText,
                  ),
                ),
        ),
      ),
    );
  }
}

class _FocusGlow extends StatefulWidget {
  const _FocusGlow({required this.child});

  final Widget child;

  @override
  State<_FocusGlow> createState() => _FocusGlowState();
}

class _FocusGlowState extends State<_FocusGlow> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final color = context.colors.primary;
    return Focus(
      // Listens only; the text field inside keeps its own focus node.
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (focused) => setState(() => _focused = focused),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: _focused ? 0.18 : 0),
              blurRadius: _focused ? 14 : 0,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: widget.child,
      ),
    );
  }
}
