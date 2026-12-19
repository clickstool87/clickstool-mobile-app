import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';

/// A green circle that draws itself, then a tick inside it.
class SuccessCheck extends StatefulWidget {
  const SuccessCheck({this.size = 72, super.key});

  final double size;

  @override
  State<SuccessCheck> createState() => _SuccessCheckState();
}

class _SuccessCheckState extends State<SuccessCheck>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) {
      _controller.value = 1;
    } else if (!_controller.isAnimating && _controller.value == 0) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = context.colors.success;
    return SizedBox.square(
      key: const ValueKey('success-check'),
      dimension: widget.size,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => CustomPaint(
          painter: _CheckPainter(
            progress: Curves.easeOutCubic.transform(_controller.value),
            color: color,
          ),
        ),
      ),
    );
  }
}

class _CheckPainter extends CustomPainter {
  _CheckPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2;
    // 0 -> 0.55: soft fill grows and the ring draws round.
    final ring = (progress / 0.55).clamp(0.0, 1.0);
    canvas.drawCircle(
      center,
      radius * (0.85 + 0.15 * ring),
      Paint()..color = color.withValues(alpha: 0.14 * ring),
    );
    final stroke = size.width * 0.06;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius - stroke),
      -math.pi / 2,
      2 * math.pi * ring,
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
    // 0.45 -> 1: the tick draws from left to right.
    final tick = ((progress - 0.45) / 0.55).clamp(0.0, 1.0);
    if (tick == 0) return;
    final a = Offset(size.width * 0.30, size.height * 0.52);
    final b = Offset(size.width * 0.44, size.height * 0.65);
    final c = Offset(size.width * 0.71, size.height * 0.38);
    final first = (a - b).distance;
    final total = first + (c - b).distance;
    final drawn = total * tick;
    final path = Path()..moveTo(a.dx, a.dy);
    if (drawn <= first) {
      final p = Offset.lerp(a, b, drawn / first)!;
      path.lineTo(p.dx, p.dy);
    } else {
      path.lineTo(b.dx, b.dy);
      final p = Offset.lerp(b, c, (drawn - first) / (total - first))!;
      path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke * 1.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_CheckPainter old) =>
      old.progress != progress || old.color != color;
}

/// Shows a small card with the animated tick and [title] (and [message]),
/// then closes by itself. Await it to continue after it has gone.
Future<void> showSuccess(
  BuildContext context, {
  required String title,
  String? message,
  Duration hold = const Duration(milliseconds: 1400),
}) async {
  HapticFeedback.mediumImpact();
  final navigator = Navigator.of(context, rootNavigator: true);
  var open = true;
  final closed = showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: title,
    barrierColor: Colors.black.withValues(alpha: 0.35),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (dialogContext, _, _) =>
        _SuccessCard(title: title, message: message),
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween(begin: 0.94, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  ).whenComplete(() => open = false);
  await Future.any([closed, Future<void>.delayed(hold)]);
  if (open) navigator.pop();
  await closed;
}

class _SuccessCard extends StatelessWidget {
  const _SuccessCard({required this.title, this.message});

  final String title;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Center(
      child: Material(
        color: colors.surface,
        borderRadius: BorderRadius.circular(22),
        elevation: 12,
        shadowColor: Colors.black.withValues(alpha: 0.25),
        child: Container(
          key: const ValueKey('success-card'),
          width: 240,
          padding: const EdgeInsets.fromLTRB(22, 26, 22, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SuccessCheck(),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colors.text,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (message != null) ...[
                const SizedBox(height: 6),
                Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: colors.mutedText, fontSize: 13),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
