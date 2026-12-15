import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

class AboutCreditsScreen extends StatelessWidget {
  const AboutCreditsScreen({super.key});

  static const _credits = [
    "Apex 3D model: generated with Microsoft TRELLIS (Hugging Face Space) from ClicksOne's own artwork and rigged with Adobe Mixamo. Confirm the TRELLIS licence before release.",
    'Motions: Adobe Mixamo animations. Mixamo characters and animations are royalty-free for commercial projects under the Mixamo FAQ terms.',
    'Some original activity motions were built from the Carnegie Mellon University Graphics Lab Motion Capture Database. Credit: CMU Graphics Lab Motion Capture Database.',
    'Grass texture: tex-grass.jpg is CC BY in the original prototype. Confirm its source and add the required attribution, or replace it with a CC0 texture.',
    'three.js: MIT licence.',
    'Specialist portraits, logo and Apex artwork: ClicksOne.',
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('About / Credits')),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        Text(
          'ClicksOne offline release',
          style: TextStyle(
            color: context.colors.text,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Apex and the specialist artwork are bundled for the local offline demo.',
          style: TextStyle(color: context.colors.mutedText),
        ),
        const SizedBox(height: 20),
        for (final credit in _credits)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.circle, size: 7, color: context.colors.accentText),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    credit,
                    style: TextStyle(color: context.colors.text, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}
