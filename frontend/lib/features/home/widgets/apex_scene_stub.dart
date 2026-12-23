import 'package:flutter/material.dart';

class ApexSceneController {
  Future<void> openAI() async {}
  Future<void> thinking() async {}
  Future<void> answer() async {}
  Future<void> closeAI() async {}
  Future<void> zoomIn() async {}
  Future<void> zoomOut() async {}
  Future<void> preview(String? hhmm) async {}
  Future<void> setSchedule(List<Map<String, dynamic>> rows) async {}
}

class ApexScene extends StatelessWidget {
  const ApexScene({
    super.key,
    required this.controller,
    this.onActivity,
    this.onReady,
  });

  final ApexSceneController controller;
  final void Function(Map<String, dynamic> activity)? onActivity;
  final VoidCallback? onReady;

  static void warmUp() {}

  @override
  Widget build(BuildContext context) {
    onReady?.call();
    return ColoredBox(
      color: const Color(0xFF120C20),
      child: Center(
        child: Text(
          'Apex island is available in the offline Android build.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white.withValues(alpha: 0.75)),
        ),
      ),
    );
  }
}
