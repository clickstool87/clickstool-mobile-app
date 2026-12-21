import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Shared motion for the whole app: one set of timings and curves so every
/// screen moves the same way. Calm and short; nothing bounces for long.
abstract final class AppMotion {
  static const fast = Duration(milliseconds: 180);
  static const medium = Duration(milliseconds: 280);
  static const slow = Duration(milliseconds: 420);

  static const enter = Curves.easeOutCubic;
  static const exit = Curves.easeInCubic;
  static const spring = Curves.easeOutBack;

  /// Gap between items that come in one after another.
  static const stagger = Duration(milliseconds: 55);

  /// The phone's "Reduce Motion" setting.
  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;
}

/// Fades [child] in while it rises a little, once, when it first appears.
/// Give list items their [index] so they arrive one after another.
class FadeSlideIn extends StatefulWidget {
  /// Only the first rows of a list come in; the rest just appear.
  static const maxAnimated = 12;

  const FadeSlideIn({
    required this.child,
    this.index = 0,
    this.offset = 14,
    super.key,
  });

  final Widget child;

  /// Position in a list; later items start a little later (capped).
  final int index;

  /// How far below its place the child starts, in logical pixels.
  final double offset;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.slow,
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _controller,
    curve: AppMotion.enter,
  );
  bool _started = false;
  Timer? _delay;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (AppMotion.reduced(context)) {
      _controller.value = 1;
      return;
    }
    // At most ~8 steps of delay, so long lists do not keep people waiting.
    final steps = widget.index.clamp(0, 8);
    if (steps == 0) {
      _controller.forward();
    } else {
      _delay = Timer(AppMotion.stagger * steps, _controller.forward);
    }
  }

  @override
  void dispose() {
    _delay?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Rows far down a list are already in place when scrolled to.
    if (widget.index >= FadeSlideIn.maxAnimated) return widget.child;
    return _animated();
  }

  Widget _animated() => AnimatedBuilder(
    animation: _curve,
    child: widget.child,
    builder: (context, child) => Opacity(
      opacity: _curve.value,
      child: Transform.translate(
        offset: Offset(0, widget.offset * (1 - _curve.value)),
        child: child,
      ),
    ),
  );
}

/// A soft light that sweeps across its children, for loading placeholders.
class Shimmer extends StatefulWidget {
  const Shimmer({required this.child, super.key});

  final Widget child;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final base = colors.isDark ? colors.surfaceMuted : const Color(0xFFECE8F5);
    final light = colors.isDark ? colors.border : const Color(0xFFF8F6FC);
    if (AppMotion.reduced(context)) {
      return ColorFiltered(
        colorFilter: ColorFilter.mode(base, BlendMode.srcIn),
        child: widget.child,
      );
    }
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final t = _controller.value * 2 - 0.5;
        return ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [base, light, base],
            stops: [
              (t - 0.3).clamp(0.0, 1.0),
              t.clamp(0.0, 1.0),
              (t + 0.3).clamp(0.0, 1.0),
            ],
          ).createShader(bounds),
          child: child,
        );
      },
    );
  }
}

/// One grey rounded block of a loading placeholder.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    this.width,
    required this.height,
    this.radius = 8,
    super.key,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}

/// Placeholder rows shaped like the list that is loading: a round or square
/// picture, two lines of text and an optional chip on the right.
class SkeletonList extends StatelessWidget {
  const SkeletonList({
    this.rows = 6,
    this.round = true,
    this.chip = false,
    this.padding = const EdgeInsets.fromLTRB(20, 16, 20, 16),
    this.label,
    super.key,
  });

  final int rows;
  final bool round;
  final bool chip;
  final EdgeInsetsGeometry padding;

  /// Read by screen readers, e.g. "Loading your chats".
  final String? label;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label ?? 'Loading',
    child: ExcludeSemantics(
      child: Shimmer(
        key: const ValueKey('skeleton-list'),
        child: ListView.separated(
          physics: const NeverScrollableScrollPhysics(),
          padding: padding,
          itemCount: rows,
          separatorBuilder: (_, _) => const SizedBox(height: 18),
          itemBuilder: (context, index) => Row(
            children: [
              SkeletonBox(width: 48, height: 48, radius: round ? 24 : 13),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(width: index.isEven ? 150 : 120, height: 13),
                    const SizedBox(height: 9),
                    const SkeletonBox(height: 11),
                  ],
                ),
              ),
              if (chip) ...[
                const SizedBox(width: 14),
                const SkeletonBox(width: 58, height: 24, radius: 10),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

/// A whole number that counts up from 0 to [value] when it first shows, and
/// rolls to new values after that.
class CountUp extends StatelessWidget {
  const CountUp({required this.value, required this.builder, super.key});

  final int value;
  final Widget Function(BuildContext context, int shown) builder;

  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduced(context)) return builder(context, value);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: const Duration(milliseconds: 700),
      curve: AppMotion.enter,
      builder: (context, shown, _) => builder(context, shown.round()),
    );
  }
}

/// Grows [child] in from slightly smaller with a fade, once. For things that
/// just arrived, like a new chat message.
class PopIn extends StatelessWidget {
  const PopIn({
    required this.child,
    this.alignment = Alignment.center,
    super.key,
  });

  final Widget child;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduced(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: AppMotion.medium,
      curve: AppMotion.enter,
      child: child,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.scale(
          scale: 0.92 + 0.08 * t,
          alignment: alignment,
          child: child,
        ),
      ),
    );
  }
}

/// Wraps each item of a column in [FadeSlideIn], one after another, leaving
/// spacing boxes as they are.
List<Widget> staggered(List<Widget> children) {
  var index = 0;
  return [
    for (final child in children)
      if (child is SizedBox && child.child == null)
        child
      else
        FadeSlideIn(index: index++, child: child),
  ];
}

/// Header content that reacts to scrolling: as the page scrolls up it rises
/// at half speed, shrinks a little and fades; pulling down (iOS bounce)
/// grows it slightly. Put it inside the header, around its content only, so
/// the header's background stays solid.
class ScrollFadeHeader extends StatelessWidget {
  const ScrollFadeHeader({
    required this.child,
    this.fadeDistance = 180,
    super.key,
  });

  final Widget child;

  /// Scroll distance over which the content fades out.
  final double fadeDistance;

  @override
  Widget build(BuildContext context) {
    final scrollable = Scrollable.maybeOf(context);
    if (scrollable == null || AppMotion.reduced(context)) return child;
    final position = scrollable.position;
    return AnimatedBuilder(
      animation: position,
      child: child,
      builder: (context, child) {
        final offset = position.hasPixels ? position.pixels : 0.0;
        final t = (offset / fadeDistance).clamp(0.0, 1.0);
        final stretch = offset < 0 ? (-offset / 600).clamp(0.0, 0.08) : 0.0;
        return Transform.translate(
          offset: Offset(0, offset > 0 ? offset * 0.5 : 0),
          child: Opacity(
            opacity: 1 - 0.85 * t,
            child: Transform.scale(scale: 1 - 0.06 * t + stretch, child: child),
          ),
        );
      },
    );
  }
}

/// A soft, slow pulse (three times) around [child] to show "this is where
/// it is now".
class Pulse extends StatefulWidget {
  const Pulse({required this.child, required this.color, super.key});

  final Widget child;
  final Color color;

  @override
  State<Pulse> createState() => _PulseState();
}

class _PulseState extends State<Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating && _controller.value == 0) {
      // Three slow breaths, then still: enough to catch the eye without
      // running (and using battery) for as long as the page is open.
      _controller.repeat(count: 3);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    child: widget.child,
    builder: (context, child) {
      final t = Curves.easeOut.transform(_controller.value);
      return DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: widget.color.withValues(alpha: 0.35 * (1 - t)),
              spreadRadius: 7 * t,
            ),
          ],
        ),
        child: child,
      );
    },
  );
}

/// Gives [child] a short wiggle whenever [trigger] goes up, e.g. the bell
/// when a new notification arrives.
class ShakeOnIncrease extends StatefulWidget {
  const ShakeOnIncrease({
    required this.trigger,
    required this.child,
    super.key,
  });

  final int trigger;
  final Widget child;

  @override
  State<ShakeOnIncrease> createState() => _ShakeOnIncreaseState();
}

class _ShakeOnIncreaseState extends State<ShakeOnIncrease>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );

  @override
  void didUpdateWidget(ShakeOnIncrease old) {
    super.didUpdateWidget(old);
    if (widget.trigger > old.trigger && !AppMotion.reduced(context)) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    child: widget.child,
    builder: (context, child) {
      final t = _controller.value;
      // Three swings that fade out, pivoting at the top like a bell.
      final angle = 0.32 * (1 - t) * math.sin(t * math.pi * 6);
      return Transform.rotate(
        angle: angle,
        alignment: Alignment.topCenter,
        child: child,
      );
    },
  );
}
