import 'package:flutter/material.dart';

import '../core/icons/app_icons.dart';
import '../core/theme/app_colors.dart';

import 'theme.dart';

class PendingTabScreen extends StatelessWidget {
  const PendingTabScreen({required this.title, super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                AppIcons.pending,
                color: ClicksoneColors.purple,
                size: 36,
              ),
              const SizedBox(height: 14),
              Text(
                '$title is pending',
                style: TextStyle(
                  color: context.colors.text,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                'This tab will be connected in a later milestone.',
                textAlign: TextAlign.center,
                style: TextStyle(color: context.colors.mutedText, fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
