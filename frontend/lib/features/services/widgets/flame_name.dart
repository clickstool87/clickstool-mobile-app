import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

/// A character's name with flickering flames and rising sparks behind it,
/// like the nameplates on the Clicksone website's "What We Do" section.
class FlameName extends StatefulWidget {
  const FlameName({
    required this.name,
    required this.color,
    this.fontSize = 30,
    this.animate = true,
    super.key,
  });

  final String name;

  /// The character's neon colour.
  final Color color;

  final double fontSize;

  /// Flames move only while true (the centre character); otherwise they
  /// stay still, to save battery.
  final bool animate;

  @override
  State<FlameName> createState() => _FlameNameState();
}

class _FlameNameState extends State<FlameName>
    with SingleTickerProviderStateMixin {
  /// Clock for all flames and sparks; each one runs on its own timing.
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: _FlamePainter.loopSeconds),
  );

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(FlameName oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final reduceMotion = WidgetsBinding
        .instance
        .platformDispatcher
        .accessibilityFeatures
        .disableAnimations;
    if (widget.animate && !reduceMotion) {
      if (!_clock.isAnimating) _clock.repeat();
    } else {
      _clock.stop();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final neon = widget.color;
    final size = widget.fontSize;
    final textStyle = TextStyle(
      fontSize: size,
      fontWeight: FontWeight.w900,
      letterSpacing: 0.3,
      height: 1,
    );

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.bottomCenter,
      children: [
        // Soft glow behind everything.
        Positioned(
          left: -size * 0.6,
          right: -size * 0.6,
          bottom: -size * 0.4,
          height: size * 1.75,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, 0.1),
                  colors: [
                    neon.withValues(alpha: 0.35),
                    neon.withValues(alpha: 0),
                  ],
                  stops: const [0, 0.7],
                ),
              ),
            ),
          ),
        ),
        // Flames and sparks.
        Positioned(
          left: -size * 0.2,
          right: -size * 0.2,
          bottom: size * 0.02,
          height: size * 1.75,
          child: IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _FlamePainter(
                  clock: _clock,
                  color: neon,
                  fontSize: size,
                  seed: widget.name.hashCode,
                ),
              ),
            ),
          ),
        ),
        // Neon outline of the name.
        Text(
          widget.name,
          maxLines: 1,
          style: textStyle.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.2
              ..color = neon,
            shadows: [
              Shadow(color: neon, blurRadius: 8),
              Shadow(color: neon, blurRadius: 16),
              Shadow(color: neon.withValues(alpha: 0.7), blurRadius: 28),
            ],
          ),
        ),
        // Bright, almost-white fill on top of the outline.
        Text(
          widget.name,
          maxLines: 1,
          style: textStyle.copyWith(
            color: Color.lerp(Colors.white, neon, 0.12),
            shadows: const [Shadow(color: Colors.white, blurRadius: 1)],
          ),
        ),
      ],
    );
  }
}

/// One flame tongue's place, size and timing.
class _Tongue {
  const _Tongue(
    this.x,
    this.width,
    this.height,
    this.seconds,
    this.delay,
    this.skew,
    this.flip,
    this.hot,
  );

  final double x, width, height, seconds, delay, skew, flip;

  /// Smaller, paler inner flame.
  final bool hot;
}

/// One spark's place and timing.
class _Ember {
  const _Ember(this.x, this.seconds, this.delay, this.tilt);

  final double x, seconds, delay, tilt;
}

class _FlamePainter extends CustomPainter {
  _FlamePainter({
    required this.clock,
    required this.color,
    required this.fontSize,
    required int seed,
  }) : _tongues = _makeTongues(seed),
       _embers = _makeEmbers(seed),
       super(repaint: clock);

  static const loopSeconds = 60;

  final Animation<double> clock;
  final Color color;
  final double fontSize;
  final List<_Tongue> _tongues;
  final List<_Ember> _embers;

  static List<_Tongue> _makeTongues(int seed) {
    final r = math.Random(seed);
    const count = 11;
    return List.generate(count, (i) {
      final x = 0.06 + 0.88 * i / (count - 1) + (r.nextDouble() - 0.5) * 0.05;
      return _Tongue(
        x,
        0.14 + r.nextDouble() * 0.08,
        0.65 + r.nextDouble() * 0.35,
        1.0 + r.nextDouble() * 0.5,
        r.nextDouble() * 1.5,
        (r.nextDouble() - 0.5) * 0.25,
        r.nextBool() ? 1 : -1,
        i % 3 == 2,
      );
    });
  }

  static List<_Ember> _makeEmbers(int seed) {
    final r = math.Random(seed + 7);
    return List.generate(
      5,
      (_) => _Ember(
        0.1 + r.nextDouble() * 0.8,
        1.6 + r.nextDouble() * 0.8,
        r.nextDouble() * 2,
        (r.nextDouble() - 0.5) * 0.6,
      ),
    );
  }

  /// Flame shape from the website, in a 40 x 100 box.
  static final Path _flame = Path()
    ..moveTo(22, 4)
    ..cubicTo(20, 17, 31, 28, 35, 47)
    ..cubicTo(39, 69, 33, 90, 20, 97)
    ..cubicTo(8, 91, 4, 73, 6, 55)
    ..cubicTo(9, 38, 18, 31, 17, 18)
    ..cubicTo(17, 12, 19, 8, 22, 4)
    ..close();

  /// The website's "wwd-tongue" keyframes:
  /// time, translateY, scaleX, scaleY, skew (deg), opacity.
  static const _frames = [
    [0.00, 0.12, 0.50, 0.35, 0.0, 0.30],
    [0.12, 0.08, 0.66, 0.53, -0.6, 0.95],
    [0.42, -0.02, 1.00, 1.00, -4.0, 0.95],
    [0.72, -0.07, 0.78, 0.94, 5.0, 0.72],
    [1.00, -0.12, 0.30, 0.74, -2.0, 0.00],
  ];

  static List<double> _frameAt(double t) {
    // Same ease as the website: cubic-bezier(.45, .05, .55, .95).
    final eased = const Cubic(0.45, 0.05, 0.55, 0.95).transform(t);
    for (var i = 0; i < _frames.length - 1; i++) {
      final a = _frames[i], b = _frames[i + 1];
      if (eased <= b[0]) {
        final f = (eased - a[0]) / (b[0] - a[0]);
        return [for (var k = 1; k < a.length; k++) lerpDouble(a[k], b[k], f)!];
      }
    }
    return _frames.last.sublist(1);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final seconds = clock.value * loopSeconds;
    final hot = Color.lerp(color, Colors.white, 0.7)!;
    final blur = MaskFilter.blur(BlurStyle.normal, fontSize * 0.04);

    for (final tongue in _tongues) {
      final t = ((seconds + tongue.delay) / tongue.seconds) % 1.0;
      final f = _frameAt(t);
      final translateY = f[0], scaleX = f[1], scaleY = f[2];
      final skewDeg = f[3], opacity = f[4];
      if (opacity <= 0.01) continue;

      var w = tongue.width * size.width;
      var h = tongue.height * size.height;
      if (tongue.hot) {
        w *= 0.56;
        h *= 0.82;
      }
      final base = Offset(tongue.x * size.width, size.height);

      canvas.save();
      canvas.translate(base.dx, base.dy + translateY * h);
      canvas.transform(
        (Matrix4.skewX(
          tongue.skew + skewDeg * math.pi / 180,
        )..scaleByDouble(scaleX * tongue.flip, scaleY, 1, 1)).storage,
      );
      // Flame box: centred on x, standing on the bottom edge.
      canvas.translate(-w / 2, -h);
      canvas.scale(w / 40, h / 100);

      final paint = Paint()
        ..maskFilter = blur
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            (tongue.hot ? Colors.white : hot).withValues(alpha: opacity),
            (tongue.hot ? hot : color).withValues(alpha: opacity),
            color.withValues(alpha: 0.8 * opacity),
            color.withValues(alpha: 0),
          ],
          stops: const [0.04, 0.4, 0.72, 0.99],
        ).createShader(const Rect.fromLTWH(0, 0, 40, 100));
      canvas.drawPath(_flame, paint);
      canvas.restore();
    }

    // Sparks rising from the flames ("wwd-ember").
    final emberSize = fontSize * 0.13;
    for (final ember in _embers) {
      final t = ((seconds + ember.delay) / ember.seconds) % 1.0;
      final p = Curves.easeOut.transform(t);
      final opacity = t < 0.15 ? t / 0.15 : 1 - (t - 0.15) / 0.85;
      final start = Offset(ember.x * size.width, size.height * 0.7);
      final travel = Offset(0.25, -1.25) * fontSize;
      final pos =
          start +
          Offset(
                travel.dx * math.cos(ember.tilt) -
                    travel.dy * math.sin(ember.tilt),
                travel.dx * math.sin(ember.tilt) +
                    travel.dy * math.cos(ember.tilt),
              ) *
              p;
      final radius = emberSize / 2 * (1 - 0.6 * p);
      canvas.drawCircle(
        pos,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Colors.white.withValues(alpha: opacity),
              color.withValues(alpha: opacity),
              color.withValues(alpha: 0),
            ],
            stops: const [0, 0.55, 1],
          ).createShader(Rect.fromCircle(center: pos, radius: radius)),
      );
    }
  }

  @override
  bool shouldRepaint(_FlamePainter old) =>
      old.color != color || old.fontSize != fontSize;
}
