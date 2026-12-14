import 'package:flutter/material.dart';

import '../../../core/icons/app_icons.dart';

/// The purple header used by Messages, the chat and Notifications, so the
/// three screens look like one feature.
class MessagesHeader extends StatelessWidget {
  const MessagesHeader({
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(20, 18, 20, 22),
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2F187A), Color(0xFF6732FF)],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: child,
    );
  }
}

/// Round-cornered back button on the purple header.
class HeaderBackButton extends StatelessWidget {
  const HeaderBackButton({super.key});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.of(context).maybePop(),
        child: const SizedBox(
          width: 38,
          height: 38,
          child: Icon(AppIcons.back, color: Colors.white, size: 20),
        ),
      ),
    );
  }
}

/// Fill for the Clicks Team avatar (white "C" on orange).
const clicksTeamAvatarColor = Color(0xFFFF8A1F);

/// Letter avatar with the brand gradient, used in the list and the chat.
class LetterAvatar extends StatelessWidget {
  const LetterAvatar({
    required this.label,
    this.size = 51,
    this.online = false,
    this.color,
    super.key,
  });

  final String label;
  final double size;
  final bool online;

  /// A solid fill instead of the default purple gradient.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
            gradient: color != null
                ? null
                : const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF7C46FF), Color(0xFF32137D)],
                  ),
            border: online
                ? Border.all(color: Colors.white.withValues(alpha: 0.6))
                : null,
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: Colors.white,
                fontSize: size * 0.43,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        if (online)
          Positioned(
            right: -1,
            bottom: -1,
            child: Container(
              width: size * 0.3,
              height: size * 0.3,
              decoration: BoxDecoration(
                color: const Color(0xFF37B980),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
            ),
          ),
      ],
    );
  }
}
