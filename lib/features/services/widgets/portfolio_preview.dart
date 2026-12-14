import 'package:flutter/material.dart';

import '../models/service_model.dart';

/// Horizontal row of sample work. Uses coloured placeholders until real
/// portfolio images are added.
class PortfolioPreview extends StatelessWidget {
  const PortfolioPreview({super.key, required this.service});

  final ServiceModel service;

  @override
  Widget build(BuildContext context) {
    final base = service.accentColor;
    final shades = [
      [base, base.withValues(alpha: 0.55)],
      [const Color(0xFFFF8A65), const Color(0xFFFFC371)],
      [const Color(0xFF26C6DA), const Color(0xFF7C4DFF)],
      [const Color(0xFF16122C), base],
    ];

    return SizedBox(
      height: 96,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: shades.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) => Container(
          width: 120,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: shades[index],
            ),
          ),
          alignment: Alignment.center,
          child: Text(service.icon, style: const TextStyle(fontSize: 30)),
        ),
      ),
    );
  }
}
