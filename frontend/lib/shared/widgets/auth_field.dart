import 'package:flutter/material.dart';

import '../../core/icons/app_icons.dart';
import '../../core/theme/app_colors.dart';
import 'keyboard.dart';

/// Text field for the sign-in, sign-up and password screens (Figma sizes).
///
/// Its error goes away as soon as the field is tapped or typed in; the form
/// checks it again when the button is pressed.
class AuthField extends StatefulWidget {
  const AuthField({
    required this.controller,
    required this.hintText,
    required this.validator,
    this.keyboardType,
    this.obscureText = false,
    this.onToggleVisibility,
    this.prefixIcon,
    this.fillColor,
    this.onEdit,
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

  /// Called when the person taps or types in the field, so a screen can hide
  /// its own message (e.g. "Wrong password") too.
  final VoidCallback? onEdit;

  @override
  State<AuthField> createState() => _AuthFieldState();
}

class _AuthFieldState extends State<AuthField> {
  final _field = GlobalKey<FormFieldState<String>>();

  /// While true the validator says "no error", to clear a shown one.
  bool _quiet = false;

  void _editing() {
    widget.onEdit?.call();
    final field = _field.currentState;
    if (field == null || !field.hasError) return;
    _quiet = true;
    field.validate();
    _quiet = false;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final widget = this.widget;
    OutlineInputBorder border(Color color, [double width = 1.2]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: color, width: width),
        );
    // A soft purple glow around the field while it is being typed in.
    return _FocusGlow(
      onFocused: _editing,
      child: TextFormField(
        key: _field,
        controller: widget.controller,
        onTap: _editing,
        onChanged: (_) => _editing(),
        keyboardType: widget.keyboardType,
        obscureText: widget.obscureText,
        validator: (value) => _quiet ? null : widget.validator(value),
        onTapOutside: dismissKeyboard,
        textInputAction: widget.obscureText
            ? TextInputAction.done
            : TextInputAction.next,
        style: TextStyle(fontSize: 14, color: c.text),
        decoration: InputDecoration(
          hintText: widget.hintText,
          hintStyle: TextStyle(color: c.mutedText, fontSize: 14),
          errorStyle: TextStyle(color: c.danger, fontSize: 12),
          filled: true,
          fillColor: widget.fillColor ?? c.field,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 15,
          ),
          border: border(c.border),
          enabledBorder: border(c.border),
          focusedBorder: border(c.primary, 1.5),
          errorBorder: border(c.danger),
          focusedErrorBorder: border(c.danger, 1.5),
          prefixIcon: widget.prefixIcon == null
              ? null
              : Icon(widget.prefixIcon, size: 19, color: c.mutedText),
          suffixIcon: widget.onToggleVisibility == null
              ? null
              : IconButton(
                  tooltip: widget.obscureText
                      ? 'Show password'
                      : 'Hide password',
                  onPressed: widget.onToggleVisibility,
                  icon: Icon(
                    widget.obscureText ? AppIcons.hide : AppIcons.show,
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
  const _FocusGlow({required this.child, this.onFocused});

  final Widget child;

  /// Called when the field gets focus (a tap, or Next from the field above).
  final VoidCallback? onFocused;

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
      onFocusChange: (focused) {
        setState(() => _focused = focused);
        if (focused) widget.onFocused?.call();
      },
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
