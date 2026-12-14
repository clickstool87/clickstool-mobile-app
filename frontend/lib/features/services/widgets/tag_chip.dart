import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

import '../theme/service_colors.dart';

/// Small rounded label for a service's categories, e.g. "Posters".
class TagChip extends StatelessWidget {
  const TagChip({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: colors.isDark ? colors.primarySoft : ServiceColors.tagBackground,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: colors.isDark ? const Color(0xFFB9A6FF) : colors.primary,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
