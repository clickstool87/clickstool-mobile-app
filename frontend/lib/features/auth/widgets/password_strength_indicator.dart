import 'package:flutter/material.dart';

import '../validation/password_validator.dart';

class PasswordStrengthIndicator extends StatelessWidget {
  const PasswordStrengthIndicator({required this.controller, super.key});

  final TextEditingController controller;

  @override
  Widget build(
    BuildContext context,
  ) => ValueListenableBuilder<TextEditingValue>(
    valueListenable: controller,
    builder: (context, value, _) {
      final policy = passwordPolicy(value.text);
      final color = switch (policy.strength) {
        'Strong' => const Color(0xFF1B9C68),
        'Medium' => const Color(0xFFB7791F),
        _ => const Color(0xFFB42318),
      };
      return Padding(
        padding: const EdgeInsets.only(top: 7, left: 4, right: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Password strength: ',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
                Text(
                  policy.strength,
                  style: TextStyle(
                    color: color,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Wrap(
              spacing: 8,
              runSpacing: 3,
              children: [
                _Requirement(label: '8 characters', passed: policy.lengthOk),
                _Requirement(label: 'uppercase', passed: policy.uppercaseOk),
                _Requirement(label: 'lowercase', passed: policy.lowercaseOk),
                _Requirement(label: 'number', passed: policy.numberOk),
                _Requirement(
                  label: 'special character',
                  passed: policy.specialOk,
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
}

class _Requirement extends StatelessWidget {
  const _Requirement({required this.label, required this.passed});

  final String label;
  final bool passed;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(
        passed ? Icons.check_circle : Icons.radio_button_unchecked,
        size: 13,
        color: passed
            ? const Color(0xFF1B9C68)
            : Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      const SizedBox(width: 3),
      Text(
        label,
        style: TextStyle(
          color: passed
              ? const Color(0xFF1B9C68)
              : Theme.of(context).colorScheme.onSurfaceVariant,
          fontSize: 10,
        ),
      ),
    ],
  );
}
