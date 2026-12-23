import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'motion.dart';

/// Where a widget sits in its scrolling page, measured from the top of the
/// visible area, before any scroll effect moves it.
class ScrollSpot {
  const ScrollSpot({
    required this.top,
    required this.size,
    required this.viewport,
    required this.remaining,
    required this.viewportBox,
  });

  /// Distance from the top of the visible area to the widget's top.
  final double top;
  final Size size;

  /// Height of the visible area.
  final double viewport;

  /// How much further the page can still scroll down.
  final double remaining;

  /// The visible area, for measuring other widgets against it.
  final RenderBox viewportBox;
}

/// How a widget looks at a given scroll position.
class ScrollLook {
  const ScrollLook({this.transform, this.opacity = 1});

  /// Applied around the widget's top-left corner.
  final Matrix4? transform;
  final double opacity;

  static const plain = ScrollLook();
}

typedef ScrollLookBuilder = ScrollLook Function(ScrollSpot spot);

/// Moves, turns or fades [child] according to where it is on screen, frame by
/// frame while the page scrolls, in both directions. Taps still land where
/// the child is drawn.
class ScrollEffect extends SingleChildRenderObjectWidget {
  const ScrollEffect({required this.look, super.child, super.key});

  final ScrollLookBuilder look;

  static ScrollableState? _vertical(BuildContext context) {
    var scrollable = Scrollable.maybeOf(context);
    while (scrollable != null &&
        axisDirectionToAxis(scrollable.axisDirection) != Axis.vertical) {
      scrollable = Scrollable.maybeOf(scrollable.context);
    }
    return scrollable;
  }

  @override
  RenderScrollEffect createRenderObject(BuildContext context) =>
      RenderScrollEffect(look, _vertical(context));

  @override
  void updateRenderObject(BuildContext context, RenderScrollEffect render) {
    render
      ..look = look
      ..scrollable = _vertical(context);
  }
}

class RenderScrollEffect extends RenderProxyBox {
  RenderScrollEffect(this._look, this._scrollable);

  ScrollLookBuilder _look;
  set look(ScrollLookBuilder value) {
    _look = value;
    markNeedsPaint();
  }

  ScrollableState? _scrollable;
  set scrollable(ScrollableState? value) {
    if (value == _scrollable) return;
    _stopListening();
    _scrollable = value;
    if (attached) _listen();
    markNeedsPaint();
  }

  ScrollPosition? _position;
  Matrix4? _transform;
  final _transformLayer = LayerHandle<TransformLayer>();
  final _opacityLayer = LayerHandle<OpacityLayer>();

  void _listen() {
    _position = _scrollable?.position;
    _position?.addListener(markNeedsPaint);
  }

  void _stopListening() {
    _position?.removeListener(markNeedsPaint);
    _position = null;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _listen();
  }

  @override
  void detach() {
    _stopListening();
    super.detach();
  }

  @override
  void dispose() {
    _transformLayer.layer = null;
    _opacityLayer.layer = null;
    super.dispose();
  }

  @override
  bool get alwaysNeedsCompositing => child != null;

  ScrollSpot? _spot() {
    final viewport = _scrollable?.context.findRenderObject();
    final position = _position;
    if (viewport is! RenderBox || !viewport.hasSize || position == null) {
      return null;
    }
    final top = MatrixUtils.transformPoint(
      getTransformTo(viewport),
      Offset.zero,
    ).dy;
    final remaining = position.hasContentDimensions && position.hasPixels
        ? math.max(0.0, position.maxScrollExtent - position.pixels)
        : 0.0;
    return ScrollSpot(
      top: top,
      size: size,
      viewport: viewport.size.height,
      remaining: remaining,
      viewportBox: viewport,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    final spot = _spot();
    final look = spot == null ? ScrollLook.plain : _look(spot);
    _transform = look.transform;
    if (look.opacity <= 0) {
      _transformLayer.layer = null;
      _opacityLayer.layer = null;
      return;
    }

    void paintFaded(PaintingContext context, Offset offset) {
      if (look.opacity >= 1) {
        _opacityLayer.layer = null;
        context.paintChild(child, offset);
        return;
      }
      _opacityLayer.layer = context.pushOpacity(
        offset,
        (look.opacity * 255).round(),
        (context, offset) => context.paintChild(child, offset),
        oldLayer: _opacityLayer.layer,
      );
    }

    final transform = look.transform;
    if (transform == null) {
      _transformLayer.layer = null;
      paintFaded(context, offset);
      return;
    }
    _transformLayer.layer = context.pushTransform(
      needsCompositing,
      offset,
      transform,
      paintFaded,
      oldLayer: _transformLayer.layer,
    );
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final transform = _transform;
    if (transform == null) return super.hitTest(result, position: position);
    return result.addWithPaintTransform(
      transform: transform,
      position: position,
      hitTest: (result, position) => super.hitTest(result, position: position),
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final own = _transform;
    if (own != null) transform.multiply(own);
  }
}

/// [matrix] applied around [alignment] of a box of [size] instead of its
/// top-left corner.
Matrix4 aroundPoint(Matrix4 matrix, Size size, Alignment alignment) {
  final pivot = alignment.alongSize(size);
  return Matrix4.translationValues(pivot.dx, pivot.dy, 0)
    ..multiply(matrix)
    ..multiply(Matrix4.translationValues(-pivot.dx, -pivot.dy, 0));
}

/// Like the Clicksone website: rows tilt up from below like a page lifting
/// off a table as they scroll into view, and sink back a little as they
/// leave at the top. Works both ways, so scrolling back up replays it.
class ScrollReveal extends StatelessWidget {
  const ScrollReveal({required this.child, super.key});

  final Widget child;

  /// How far a row travels on screen while it settles.
  static const travel = 170.0;

  static ScrollLook look(ScrollSpot spot) {
    // At the end of the page every row must be fully in place, even one that
    // can never scroll up far enough to finish on its own.
    final room = spot.viewport - (spot.top - spot.remaining);
    final distance = math.min(travel, room);
    final enter = distance <= 0
        ? 1.0
        : ((spot.viewport - spot.top) / distance).clamp(0.0, 1.0);
    final leave = spot.top >= 0
        ? 0.0
        : (-spot.top / math.max(spot.size.height, 1)).clamp(0.0, 1.0);
    if (enter >= 1 && leave <= 0) return ScrollLook.plain;

    final t = Curves.easeOutCubic.transform(enter);
    final matrix = Matrix4.identity()
      ..setEntry(3, 2, 0.0016)
      ..translateByDouble(0, 56 * (1 - t), 0, 1)
      ..rotateX(0.62 * (1 - t))
      ..scaleByDouble(
        (0.9 + 0.1 * t) * (1 - 0.06 * leave),
        (0.9 + 0.1 * t) * (1 - 0.06 * leave),
        1,
        1,
      );
    return ScrollLook(
      transform: aroundPoint(matrix, spot.size, Alignment.bottomCenter),
      opacity: ((0.1 + 0.9 * t) * (1 - 0.45 * leave)).clamp(0.0, 1.0),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduced(context)) return child;
    return ScrollEffect(
      look: look,
      child: RepaintBoundary(child: child),
    );
  }
}

/// The website's "1, 2, 3" pages: while the page scrolls, each card stops
/// near the top and the next one slides up over it; the card underneath
/// tips back, shrinks and dims like a page being turned. When the last card
/// arrives the whole stack scrolls on together.
class StickyStack extends StatefulWidget {
  const StickyStack({
    required this.children,
    this.gap = 10,
    this.peek = 12,
    this.stickAt,
    super.key,
  });

  final List<Widget> children;
  final double gap;

  /// How much of each card underneath stays visible.
  final double peek;

  /// Distance from the top of the screen where cards stop; below the status
  /// bar by default.
  final double? stickAt;

  @override
  State<StickyStack> createState() => _StickyStackState();
}

class _StickyStackState extends State<StickyStack> {
  late List<GlobalKey> _keys = _makeKeys();

  List<GlobalKey> _makeKeys() => [
    for (var i = 0; i < widget.children.length; i++) GlobalKey(),
  ];

  @override
  void didUpdateWidget(StickyStack old) {
    super.didUpdateWidget(old);
    if (old.children.length != widget.children.length) _keys = _makeKeys();
  }

  double? _layoutTop(int i, RenderBox viewport) {
    final box = _keys[i].currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return MatrixUtils.transformPoint(
      box.getTransformTo(viewport),
      Offset.zero,
    ).dy;
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.children.length;
    if (AppMotion.reduced(context) || count < 2) {
      return Column(
        children: [
          for (final child in widget.children)
            Padding(
              padding: EdgeInsets.only(bottom: widget.gap),
              child: child,
            ),
        ],
      );
    }
    final stickAt = widget.stickAt ?? MediaQuery.paddingOf(context).top + 14;
    return Column(
      children: [
        for (var i = 0; i < count; i++)
          Padding(
            padding: EdgeInsets.only(bottom: widget.gap),
            child: ScrollEffect(
              key: _keys[i],
              look: (spot) {
                final last = _layoutTop(count - 1, spot.viewportBox);
                if (last == null || i == count - 1) return ScrollLook.plain;
                final stick = stickAt + i * widget.peek;
                final lastStick = stickAt + (count - 1) * widget.peek;
                final maxShift = math.max(
                  0.0,
                  (last - spot.top) - (lastStick - stick),
                );
                final shift = (stick - spot.top).clamp(0.0, maxShift);
                if (shift <= 0) return ScrollLook.plain;
                // How many cards have slid over this one (0 to 1 for the
                // first, more for the cards after it).
                final covered = (shift / (spot.size.height + widget.gap)).clamp(
                  0.0,
                  1.0,
                );
                final turn = Matrix4.identity()
                  ..setEntry(3, 2, 0.0012)
                  ..rotateX(-0.42 * covered)
                  ..scaleByDouble(1 - 0.08 * covered, 1 - 0.08 * covered, 1, 1);
                return ScrollLook(
                  transform: Matrix4.translationValues(0, shift, 0)
                    ..multiply(
                      aroundPoint(turn, spot.size, Alignment.topCenter),
                    ),
                  opacity: 1 - 0.35 * covered,
                );
              },
              child: RepaintBoundary(child: widget.children[i]),
            ),
          ),
      ],
    );
  }
}

/// Turns [child] down into place like a page of a book, hinged at its top
/// edge, once it scrolls into view. Give cards an [index] so they turn one
/// after another: page 1, then 2, then 3.
class PageFlipIn extends StatefulWidget {
  const PageFlipIn({required this.child, this.index = 0, super.key});

  final Widget child;
  final int index;

  @override
  State<PageFlipIn> createState() => _PageFlipInState();
}

class _PageFlipInState extends State<PageFlipIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 720),
  );
  ScrollPosition? _position;
  bool _started = false;
  Timer? _delay;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    if (AppMotion.reduced(context)) {
      _started = true;
      _controller.value = 1;
      return;
    }
    _position?.removeListener(_check);
    _position = ScrollEffect._vertical(context)?.position;
    _position?.addListener(_check);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  void _check() {
    if (_started || !mounted) return;
    final box = context.findRenderObject();
    final viewport = ScrollEffect._vertical(
      context,
    )?.context.findRenderObject();
    var visible = true;
    if (box is RenderBox && viewport is RenderBox && box.hasSize) {
      final top = box.localToGlobal(Offset.zero, ancestor: viewport).dy;
      visible = top < viewport.size.height * 0.92;
    }
    if (!visible) return;
    _started = true;
    _position?.removeListener(_check);
    _delay = Timer(
      Duration(milliseconds: 120 + 170 * widget.index),
      _controller.forward,
    );
  }

  @override
  void dispose() {
    _delay?.cancel();
    _position?.removeListener(_check);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    child: widget.child,
    builder: (context, child) {
      if (_controller.isCompleted) return child!;
      final t = _controller.value;
      final turn = Curves.easeOutBack.transform(t);
      return Opacity(
        opacity: Curves.easeOut.transform(t.clamp(0.0, 1.0)),
        child: Transform(
          alignment: Alignment.topCenter,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0018)
            ..rotateX(-(math.pi / 2) * (1 - turn)),
          child: child,
        ),
      );
    },
  );
}
