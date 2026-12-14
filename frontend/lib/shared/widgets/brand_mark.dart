import 'package:flutter/material.dart';

import '../../app/theme.dart';

class BrandMark extends StatelessWidget {
  const BrandMark({this.compact = false, super.key});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final size = compact ? 34.0 : 68.0;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: ClicksoneColors.purple,
        borderRadius: BorderRadius.circular(compact ? 9 : 20),
        boxShadow: compact
            ? null
            : [
                BoxShadow(
                  color: ClicksoneColors.purple.withValues(alpha: 0.35),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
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
              fontSize: compact ? 20 : 36,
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
            fontSize: 23,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          'Design. Create. Inspire.',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.72),
            fontSize: 9,
            letterSpacing: 1.1,
          ),
        ),
      ],
    );
  }
}
