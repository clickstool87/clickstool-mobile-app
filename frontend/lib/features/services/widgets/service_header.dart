import 'package:flutter/material.dart';

import '../../../core/icons/app_icons.dart';

import '../../../app/theme.dart';
import '../theme/service_colors.dart';
import '../models/service_model.dart';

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

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(20, topPadding + 12, 20, 24 + sheetOverlap),
      decoration: BoxDecoration(
        color: ClicksoneColors.background,
        gradient: RadialGradient(
          center: const Alignment(0.6, -0.4),
          radius: 1.3,
          colors: [
            service.accentColor.withValues(alpha: 0.4),
            ClicksoneColors.background,
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _BackButton(onTap: onBack ?? () => Navigator.maybePop(context)),
          const SizedBox(height: 14),
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: service.accentColor,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(service.icon, color: Colors.white, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      service.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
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
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: const SizedBox(
          width: 36,
          height: 36,
          child: Icon(AppIcons.back, color: Colors.white, size: 20),
        ),
      ),
    );
  }
}
