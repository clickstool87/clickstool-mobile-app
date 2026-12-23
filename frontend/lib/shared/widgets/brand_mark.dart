import 'package:flutter/material.dart';
import 'motion.dart';

import '../../app/theme.dart';

/// The auth brand mark. [compact] is the size on auth headers; [emblem]
/// opts the ClicksOne artwork in for the updated auth screens.
class BrandMark extends StatelessWidget {
  const BrandMark({this.compact = false, this.emblem = false, super.key});

  final bool compact;
  final bool emblem;

  @override
  Widget build(BuildContext context) {
    final size = compact ? 50.0 : 92.0;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: emblem ? const Color(0xFFFFFFFF) : ClicksoneColors.purple,
        borderRadius: BorderRadius.circular(compact ? 14 : 26),
        boxShadow: [
          BoxShadow(
            color: ClicksoneColors.purple.withValues(alpha: 0.4),
            blurRadius: compact ? 14 : 26,
            offset: Offset(0, compact ? 4 : 10),
          ),
        ],
      ),
      child: SizedBox(
        width: size,
        height: size,
        child: emblem
            ? ClipRect(
                child: Transform.scale(
                  // The source PNG has large transparent margins. Scaling
                  // the full image makes its visible artwork fill roughly
                  // two-thirds of the badge while keeping the cursor intact.
                  scale: 1.3,
                  child: Image.asset(
                    'assets/brand/clicksone-emblem.png',
                    semanticLabel: 'ClicksOne emblem',
                    fit: BoxFit.contain,
                  ),
                ),
              )
            : Center(
                child: Text(
                  'C',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: compact ? 26 : 48,
                    fontWeight: FontWeight.w700,
                    height: 1,
                  ),
                ),
              ),
      ),
    );
  }
}

class ClicksoneWordmark extends StatelessWidget {
  const ClicksoneWordmark({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const WordReveal(
          'Clicksone',
          style: TextStyle(
            color: Colors.white,
            fontSize: 32,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 6),
        WordReveal(
          'Design. Create. Inspire.',
          delay: const Duration(milliseconds: 280),
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.85),
            fontSize: 14,
            letterSpacing: 1.6,
          ),
        ),
      ],
    );
  }
}
