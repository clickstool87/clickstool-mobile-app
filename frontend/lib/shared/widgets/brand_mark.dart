import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// The purple "C" logo. [compact] is the size on the auth headers.
class BrandMark extends StatelessWidget {
  const BrandMark({this.compact = false, super.key});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final size = compact ? 58.0 : 112.0;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: ClicksoneColors.purple,
        borderRadius: BorderRadius.circular(compact ? 16 : 30),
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
        child: Center(
          child: Text(
            'C',
            style: TextStyle(
              color: Colors.white,
              fontSize: compact ? 30 : 60,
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
        const Text(
          'Clicksone',
          style: TextStyle(
            color: Colors.white,
            fontSize: 38,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Design. Create. Inspire.',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.85),
            fontSize: 16,
            letterSpacing: 1.8,
          ),
        ),
      ],
    );
  }
}
