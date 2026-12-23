import 'package:flutter/material.dart';

import '../../../core/icons/app_icons.dart';

import '../theme/service_colors.dart';
import '../models/service_model.dart';
import '../../../shared/widgets/app_back_button.dart';
import '../../../shared/widgets/motion.dart';

/// Dark header with the service's colour glow, back button, icon tile,
/// title and rating.
class ServiceHeader extends StatelessWidget {
  const ServiceHeader({super.key, required this.service, this.onBack});

  final ServiceModel service;
  final VoidCallback? onBack;

  /// How far the white sheet below overlaps this header.
  static const double sheetOverlap = 28;

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.paddingOf(context).top;

    // Figma: near-black header with a deep glow of the service colour in
    // the middle, darker towards the edges and the bottom.
    const base = Color(0xFF0E0B1C);
    final glow = Color.lerp(service.accentColor, base, 0.55)!;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: base,
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [base, glow, glow, base],
          stops: const [0, 0.38, 0.62, 1],
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [base.withValues(alpha: 0), base.withValues(alpha: 0.75)],
          ),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            topPadding + 12,
            20,
            24 + sheetOverlap,
          ),
          child: ScrollFadeHeader(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _BackButton(onTap: onBack ?? () => Navigator.maybePop(context)),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _IconTileIn(
                      child: Container(
                        width: 52,
                        height: 52,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: service.accentColor,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          service.icon,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          WordReveal(
                            service.title,
                            maxLines: 2,
                            delay: const Duration(milliseconds: 160),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 21,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          if (service.reviewCount > 0)
                            Row(
                              children: [
                                const Icon(
                                  AppIcons.star,
                                  size: 16,
                                  color: ServiceColors.rating,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  service.rating.toStringAsFixed(1),
                                  style: const TextStyle(
                                    color: ServiceColors.rating,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  '(${service.reviewCount} reviews)',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.7),
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            )
                          else
                            Text(
                              'Meet ${service.characterName}',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.7),
                                fontSize: 13,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppBackButton(onPressed: onTap);
}

/// The service's icon tile spins and springs into place as the page opens.
class _IconTileIn extends StatelessWidget {
  const _IconTileIn({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduced(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutBack,
      child: child,
      builder: (context, t, child) => Transform.rotate(
        angle: -0.6 * (1 - t),
        child: Transform.scale(scale: 0.4 + 0.6 * t, child: child),
      ),
    );
  }
}
