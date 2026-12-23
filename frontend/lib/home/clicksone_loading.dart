// ClicksOne loading screen. It covers the whole home screen while Apex's island gets ready,
// then fades out. Same colours, logo and words as the island's own loading screen,
// so the change from one to the other cannot be seen.

import 'package:flutter/material.dart';

class ClicksOneLoading extends StatefulWidget {
  const ClicksOneLoading({super.key, required this.visible});
  final bool visible;

  @override
  State<ClicksOneLoading> createState() => _ClicksOneLoadingState();
}

class _ClicksOneLoadingState extends State<ClicksOneLoading> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2700))..repeat();
  bool _gone = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_gone) return const SizedBox.shrink();
    return IgnorePointer(
      ignoring: !widget.visible,
      child: AnimatedOpacity(
        opacity: widget.visible ? 1 : 0,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOut,
        onEnd: () {
          if (!widget.visible && mounted) {
            _c.stop();
            setState(() => _gone = true);
          }
        },
        child: Material(
          color: const Color(0xFF1F1447),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0, -0.08),
                radius: 0.95,
                colors: [Color(0xFF8F78CF), Color(0xFF60449B), Color(0xFF2F2060), Color(0xFF1F1447)],
                stops: [0, 0.42, 0.78, 1],
              ),
            ),
            child: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                SizedBox(
                  width: 300,
                  height: 300,
                  child: Stack(alignment: Alignment.center, children: [
                    Positioned.fill(child: CustomPaint(painter: _Rings(_c))),
                    Image.asset('assets/brand/logo-full.png', width: 196, semanticLabel: 'ClicksOne'),
                  ]),
                ),
                const Text("Waking up Apex's island",
                    style: TextStyle(color: Color(0xFFE4DCFA), fontSize: 13, fontWeight: FontWeight.w500)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _Rings extends CustomPainter {
  _Rings(this.t) : super(repaint: t);
  final Animation<double> t;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    for (var i = 0; i < 3; i++) {
      final p = (t.value + i / 3) % 1.0;
      final grow = Curves.easeOut.transform(p);
      final fade = p < 0.18 ? p / 0.18 : (1 - p) / 0.82;
      canvas.drawCircle(
        centre,
        size.width / 2 * (0.35 + 0.65 * grow),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = Color.fromRGBO(255, 255, 255, 0.28 * fade),
      );
    }
  }

  @override
  bool shouldRepaint(_Rings old) => false;
}
