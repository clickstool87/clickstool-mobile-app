import 'package:flutter/material.dart';

import 'theme.dart';

class PendingTabScreen extends StatelessWidget {
  const PendingTabScreen({required this.title, super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F7FC),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.hourglass_empty_rounded,
                color: ClicksoneColors.purple,
                size: 36,
              ),
              const SizedBox(height: 14),
              Text(
                '$title is pending',
                style: const TextStyle(
                  color: ClicksoneColors.text,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 7),
              const Text(
                'This tab will be connected in a later milestone.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: ClicksoneColors.mutedText,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
