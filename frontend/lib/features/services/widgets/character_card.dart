import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../models/service_model.dart';
import 'flame_name.dart';

/// A specialist character: glowing name above, character card in the
/// middle and the service name below, like the Clicksone website.
class CharacterCard extends StatelessWidget {
  const CharacterCard({
    required this.service,
    required this.focused,
    required this.onTap,
    super.key,
  });

  final ServiceModel service;

  /// True for the character in the centre of the carousel.
  final bool focused;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = service.characterColor;

    return Semantics(
      button: true,
      label: '${service.characterName}, ${service.title}',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FlameName(
              name: service.characterName,
              color: color,
              animate: focused,
            ),
            const SizedBox(height: 14),
            Flexible(
              child: AspectRatio(
                aspectRatio: 0.68,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: color.withValues(alpha: focused ? 0.9 : 0.4),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: color.withValues(alpha: focused ? 0.55 : 0.2),
                        blurRadius: focused ? 36 : 16,
                        spreadRadius: focused ? 2 : 0,
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(21),
                    child: service.characterImage == null
                        ? _CharacterPlaceholder(service: service)
                        : Image.asset(
                            service.characterImage!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) =>
                                _CharacterPlaceholder(service: service),
                          ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              service.title,
              maxLines: 2,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.colors.text.withValues(alpha: 0.85),
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shown until the character PNGs are added to the project.
class _CharacterPlaceholder extends StatelessWidget {
  const _CharacterPlaceholder({required this.service});

  final ServiceModel service;

  @override
  Widget build(BuildContext context) {
    final color = service.characterColor;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0.55),
            const Color(0xFF1A1433),
            color.withValues(alpha: 0.35),
          ],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              service.characterName[0],
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.9),
                fontSize: 72,
                fontWeight: FontWeight.w900,
                shadows: [Shadow(color: color, blurRadius: 24)],
              ),
            ),
            Icon(service.icon, color: Colors.white, size: 28),
          ],
        ),
      ),
    );
  }
}
