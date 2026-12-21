import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Where the last finger touched the screen, so a page can grow out of the
/// thing that was tapped. Set by [TapOrigin.tracker] at the app's root.
abstract final class TapOrigin {
  static Offset? _last;
  static DateTime? _at;

  static Widget tracker(Widget child) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (event) {
      _last = event.position;
      _at = DateTime.now();
    },
    child: child,
  );

  /// The last touch, if it was just now.
  static Offset? get recent {
    final at = _at;
    if (at == null || DateTime.now().difference(at).inMilliseconds > 1500) {
      return null;
    }
    return _last;
  }
}

final _origins = Expando<Rect>('page origin');

/// A page that opens out of [from]: the card, row or tile that was tapped
/// (or, if that is the whole screen, the spot the finger touched) grows into
/// the new screen, and shrinks back into it on the way back.
MaterialPageRoute<T> expandRoute<T>(
  BuildContext from,
  WidgetBuilder builder, {
  RouteSettings? settings,
}) {
  final route = MaterialPageRoute<T>(builder: builder, settings: settings);
  final origin = _originOf(from);
  if (origin != null) _origins[route] = origin;
  return route;
}

/// Opens [builder] with [expandRoute] from [from].
Future<T?> pushExpanded<T>(
  BuildContext from,
  WidgetBuilder builder, {
  bool rootNavigator = false,
}) => Navigator.of(
  from,
  rootNavigator: rootNavigator,
).push(expandRoute<T>(from, builder));

Rect? _originOf(BuildContext context) {
  final screen = MediaQuery.maybeSizeOf(context);
  if (screen == null) return null;
  final box = context.findRenderObject();
  if (box is RenderBox && box.attached && box.hasSize) {
    final rect = MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
    // A card or a row: open out of it.
    if (rect.width * rect.height < screen.width * screen.height * 0.6) {
      return rect;
    }
  }
  final touch = TapOrigin.recent;
  if (touch == null) return null;
  return _cardAt(context, touch, screen) ??
      Rect.fromCenter(center: touch, width: 56, height: 56);
}

/// The card or row under [touch]: the innermost thing there that is at
/// least a finger tall and either wide (a row) or tall (a card), but not
/// the whole screen.
Rect? _cardAt(BuildContext context, Offset touch, Size screen) {
  final view = View.maybeOf(context);
  if (view == null) return null;
  final result = HitTestResult();
  RendererBinding.instance.hitTestInView(result, touch, view.viewId);
  for (final entry in result.path) {
    final target = entry.target;
    if (target is! RenderBox || !target.attached || !target.hasSize) continue;
    final rect = MatrixUtils.transformRect(
      target.getTransformTo(null),
      Offset.zero & target.size,
    );
    if (rect.width * rect.height >= screen.width * screen.height * 0.6) {
      return null;
    }
    if (rect.height >= 44 &&
        (rect.width >= screen.width * 0.4 ||
            rect.height >= screen.height * 0.2)) {
      return rect;
    }
  }
  return null;
}

/// The whole app's page transitions, the same on Android and iOS.
///
/// * A page opened with [expandRoute] grows out of what was tapped, with
///   rounded corners that straighten as it fills the screen.
/// * Every other page slides in from the right (and can be swiped back on
///   iPhone).
/// * The page underneath sinks back: it shrinks a little, rounds its corners
///   and dims, like a card behind the new one.
class ClicksonePageTransitionsBuilder extends PageTransitionsBuilder {
  const ClicksonePageTransitionsBuilder();

  static const _slide = CupertinoPageTransitionsBuilder();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 460);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 380);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) {
      return FadeTransition(opacity: animation, child: child);
    }
    final origin = _origins[route];
    final entering = origin == null
        ? _slide.buildTransitions(
            route,
            context,
            animation,
            secondaryAnimation,
            child,
          )
        : _Expand(animation: animation, origin: origin, child: child);
    return _SinkBack(animation: secondaryAnimation, child: entering);
  }
}

class _Expand extends AnimatedWidget {
  const _Expand({
    required Animation<double> animation,
    required this.origin,
    required this.child,
  }) : super(listenable: animation);

  final Rect origin;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final animation = listenable as Animation<double>;
    final size = MediaQuery.sizeOf(context);
    final t = Curves.easeInOutCubicEmphasized.transform(animation.value);
    final rect = Rect.lerp(origin, Offset.zero & size, t)!;
    final radius = lerpDouble(26, 0, t)!;
    // The new page's content grows from about the card's width to the
    // screen's, so it looks like the card itself opening up.
    final from = math.min(1.0, origin.width / size.width).clamp(0.55, 1.0);
    final scale = lerpDouble(from, 1, t)!;
    final fade = const Interval(0, 0.4).transform(animation.value);
    return Stack(
      children: [
        // A soft shadow under the growing card.
        Positioned.fromRect(
          rect: rect,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(radius),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.25 * (1 - t)),
                    blurRadius: 30,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: ClipRRect(
            clipper: _RectClipper(rect, radius),
            child: Opacity(
              opacity: fade,
              child: Transform.scale(
                scale: scale,
                alignment: FractionalOffset(
                  (rect.center.dx / size.width).clamp(0.0, 1.0),
                  (rect.center.dy / size.height).clamp(0.0, 1.0),
                ),
                child: child,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _RectClipper extends CustomClipper<RRect> {
  const _RectClipper(this.rect, this.radius);

  final Rect rect;
  final double radius;

  @override
  RRect getClip(Size size) =>
      RRect.fromRectAndRadius(rect, Radius.circular(radius));

  @override
  bool shouldReclip(_RectClipper oldClipper) =>
      oldClipper.rect != rect || oldClipper.radius != radius;
}

/// The page underneath a new one: shrinks a little, rounds its corners and
/// dims. Keeps the same widgets at rest so the page's state is untouched.
class _SinkBack extends AnimatedWidget {
  const _SinkBack({required Animation<double> animation, required this.child})
    : super(listenable: animation);

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final value = (listenable as Animation<double>).value;
    final t = Curves.easeOutCubic.transform(value);
    return Transform.scale(
      scale: 1 - 0.07 * t,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22 * t),
        clipBehavior: value == 0 ? Clip.none : Clip.antiAlias,
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            child,
            Positioned.fill(
              child: IgnorePointer(
                child: ColoredBox(
                  color: Colors.black.withValues(alpha: 0.35 * t),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Used by both themes. To go back to the platform defaults, remove
/// `pageTransitionsTheme: appPageTransitions` from AppThemes.
const appPageTransitions = PageTransitionsTheme(
  builders: {
    TargetPlatform.android: ClicksonePageTransitionsBuilder(),
    TargetPlatform.iOS: ClicksonePageTransitionsBuilder(),
  },
);
