import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

import '../../../app/theme.dart';
import '../theme/service_colors.dart';
import '../models/service_model.dart';
import '../../../shared/widgets/press_feedback.dart';

/// One package option. The selected package uses the dark style from the
/// Figma design; the popular package shows a "POPULAR" badge.
class PackageCard extends StatelessWidget {
  const PackageCard({
    super.key,
    required this.package,
    required this.isSelected,
    required this.onTap,
  });

  final ServicePackage package;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final titleColor = isSelected ? Colors.white : colors.text;
    final detailsColor = isSelected
        ? Colors.white.withValues(alpha: 0.75)
        : colors.mutedText;
    final priceColor = isSelected
        ? ServiceColors.popularPrice
        : colors.accentText;

    return GestureDetector(
      onTap: withSelectHaptic(onTap),
      // The chosen package lifts a little.
      child: AnimatedScale(
        scale: isSelected ? 1.02 : 1,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutBack,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: isSelected ? ServiceColors.cardDark : colors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              // In dark mode the selected card gets a purple edge so it still
              // stands out from the dark page.
              color: isSelected
                  ? (colors.isDark ? colors.primary : ServiceColors.cardDark)
                  : colors.border,
              width: 1.5,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: colors.primary.withValues(alpha: 0.25),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : null,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      package.name,
                      style: TextStyle(
                        color: titleColor,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      package.details,
                      style: TextStyle(color: detailsColor, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (package.isPopular) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: ServiceColors.popularBadge,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'POPULAR',
                        style: TextStyle(
                          color: ClicksoneColors.text,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                  ],
                  Text(
                    package.formattedPrice,
                    style: TextStyle(
                      color: priceColor,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
