import 'package:flutter/material.dart';

import '../../app/theme.dart';
import 'app_back_button.dart';

/// Dark header with a back button, a big title and a line under it, used by
/// Forgot Password, Change Password and Reset Password (Figma: Forgot
/// Password). Straight bottom edge; runs up under the status bar.
class AuthPageHeader extends StatelessWidget {
  const AuthPageHeader({
    required this.title,
    required this.subtitle,
    required this.onBack,
    this.backTooltip = 'Back',
    super.key,
  });

  final String title;
  final String subtitle;
  final VoidCallback onBack;
  final String backTooltip;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(24, top + 10, 24, 24),
      decoration: ClicksoneColors.headerDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppBackButton(onPressed: onBack, tooltip: backTooltip),
          const SizedBox(height: 26),
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: const TextStyle(color: Color(0xFFD9D3E6), fontSize: 16),
          ),
        ],
      ),
    );
  }
}
