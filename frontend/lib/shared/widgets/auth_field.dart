import 'package:flutter/material.dart';

class AuthField extends StatelessWidget {
  const AuthField({
    required this.controller,
    required this.hintText,
    required this.validator,
    this.keyboardType,
    this.obscureText = false,
    this.onToggleVisibility,
    this.prefixIcon,
    super.key,
  });

  final TextEditingController controller;
  final String hintText;
  final String? Function(String?) validator;
  final TextInputType? keyboardType;
  final bool obscureText;
  final VoidCallback? onToggleVisibility;
  final IconData? prefixIcon;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscureText,
      validator: validator,
      textInputAction: obscureText
          ? TextInputAction.done
          : TextInputAction.next,
      style: const TextStyle(fontSize: 12, color: Colors.black87),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: const TextStyle(color: Color(0xFF9D98A8), fontSize: 11),
        prefixIcon: prefixIcon == null
            ? null
            : Icon(prefixIcon, size: 14, color: const Color(0xFF8D879D)),
        suffixIcon: onToggleVisibility == null
            ? null
            : IconButton(
                tooltip: obscureText ? 'Show password' : 'Hide password',
                onPressed: onToggleVisibility,
                icon: Icon(
                  obscureText
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 17,
                  color: const Color(0xFF8D879D),
                ),
              ),
      ),
    );
  }
}
