import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/theme.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/page_transitions.dart';
import '../../../shared/widgets/motion.dart';
import '../data/services_data.dart';
import '../data/services_repository.dart';
import '../theme/service_colors.dart';
import '../models/service_model.dart';
import '../widgets/character_card.dart';
import 'service_detail_screen.dart';

/// Services tab: the 14 specialist characters from the Clicksone website.
///
/// The characters slowly move along on their own, in an endless loop. Swipe
/// or tap a character to bring it to the centre; tap the centre character or
/// "View Packages" to open its Service screen.
class ServicesScreen extends StatefulWidget {
  const ServicesScreen({super.key});

  /// How long each character stays in the centre before the next one comes.
  static const autoMoveInterval = Duration(milliseconds: 3200);

  /// How long the slow slide to the next character takes.
  static const autoMoveDuration = Duration(milliseconds: 1400);

  @override
  State<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends State<ServicesScreen>
    with SingleTickerProviderStateMixin {
  static final _count = servicesData.length;

  /// Start far from page 0 so the carousel can loop endlessly both ways.
  static final _startPage = _count * 1000;

  final _pageController = PageController(
    viewportFraction: 0.58,
    initialPage: _startPage,
  );

  /// Drives the gentle up-and-down float of the centre character.
  late final AnimationController _float = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  )..repeat(reverse: true);

  Timer? _autoMove;
  int _page = _startPage;

  /// The catalog: the app's data, then Firestore's texts and prices.
  final _catalog = ServicesRepository.shared.catalog;

  List<ServiceModel> get _services =>
      _catalog.value.length == _count ? _catalog.value : servicesData;

  ServiceModel get _selected => _services[_page % _count];

  void _catalogChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _catalog.addListener(_catalogChanged);
    unawaited(ServicesRepository.shared.load());
    _startAutoMove();
  }

  @override
  void dispose() {
    _catalog.removeListener(_catalogChanged);
    _autoMove?.cancel();
    _pageController.dispose();
    _float.dispose();
    super.dispose();
  }

  void _startAutoMove() {
    _autoMove?.cancel();
    _autoMove = Timer.periodic(ServicesScreen.autoMoveInterval, (_) {
      // Stay still while another tab or a Service screen is showing.
      final visible =
          mounted &&
          TickerMode.valuesOf(context).enabled &&
          (ModalRoute.of(context)?.isCurrent ?? true);
      if (!visible || !_pageController.hasClients) return;
      _pageController.animateToPage(
        _page + 1,
        duration: ServicesScreen.autoMoveDuration,
        curve: Curves.easeInOutCubic,
      );
    });
  }

  void _stopAutoMove() => _autoMove?.cancel();

  void _goTo(int page) {
    _pageController.animateToPage(
      page,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  /// Opens the service out of [from]: the character card or the button.
  void _open(ServiceModel service, BuildContext from) {
    pushExpanded<void>(
      from,
      (_) => ServiceDetailScreen(service: service),
      rootNavigator: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final glow = _selected.characterColor;
    final colors = context.colors;
    // Light mode: soft glow on the light background. Dark mode: the night
    // scene from Figma.
    final middle = colors.isDark
        ? const Color(0xFF1B1238)
        : const Color(0xFFF1ECFF);
    final edge = colors.isDark ? ClicksoneColors.background : colors.background;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: colors.statusBar,
      child: Scaffold(
        backgroundColor: edge,
        body: TweenAnimationBuilder<Color?>(
          tween: ColorTween(end: glow),
          duration: const Duration(milliseconds: 700),
          builder: (context, color, child) => DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0, -0.1),
                radius: 1.0,
                colors: [
                  (color ?? glow).withValues(
                    alpha: colors.isDark ? 0.28 : 0.22,
                  ),
                  middle,
                  edge,
                ],
                stops: const [0, 0.55, 1],
              ),
            ),
            child: child,
          ),
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                const _Header(),
                Expanded(
                  // Pause while the user touches the carousel, then carry on.
                  child: Listener(
                    onPointerDown: (_) => _stopAutoMove(),
                    onPointerUp: (_) => _startAutoMove(),
                    onPointerCancel: (_) => _startAutoMove(),
                    child: _buildCarousel(),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(40, 8, 40, 22),
                  child: Builder(
                    builder: (button) => _ViewPackagesButton(
                      color: glow,
                      onPressed: () => _open(_selected, button),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCarousel() {
    return PageView.builder(
      controller: _pageController,
      onPageChanged: (page) => setState(() => _page = page),
      itemBuilder: (context, page) {
        final service = _services[page % _count];
        return AnimatedBuilder(
          animation: Listenable.merge([_pageController, _float]),
          builder: (context, child) {
            final current =
                _pageController.hasClients &&
                    _pageController.position.hasContentDimensions
                ? _pageController.page ?? _page.toDouble()
                : _page.toDouble();
            // 0 for the centre card, 1 for its neighbours and beyond; the
            // sign says which side the card is on.
            final offset = (page - current).clamp(-1.5, 1.5);
            final distance = offset.abs().clamp(0.0, 1.0);
            final scale = 1 - 0.26 * distance;
            final opacity = 1 - 0.5 * distance;
            final lift = (1 - distance) * math.sin(_float.value * math.pi) * -8;
            // Side cards turn away like pages of an open book (the
            // website's 3D orbit), the centre one faces the user.
            final turn = Matrix4.identity()
              ..setEntry(3, 2, 0.0014)
              ..rotateY(-0.62 * offset.clamp(-1.0, 1.0))
              ..rotateZ(0.04 * offset.clamp(-1.0, 1.0));

            final moved = Transform.translate(
              offset: Offset(
                -18 * offset.clamp(-1.0, 1.0),
                lift + 26 * distance,
              ),
              child: Transform(
                transform: turn,
                alignment: Alignment.center,
                child: Transform.scale(scale: scale, child: child),
              ),
            );
            // The centre card needs no see-through layer (cheaper on phones).
            return opacity > 0.99
                ? moved
                : Opacity(opacity: opacity, child: moved);
          },
          // Drawn once and reused while the cards float and turn, instead
          // of redrawing the picture, glow and shadows every frame.
          child: RepaintBoundary(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              child: Builder(
                builder: (card) => CharacterCard(
                  service: service,
                  focused: page == _page,
                  onTap: () =>
                      page == _page ? _open(service, card) : _goTo(page),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
      child: Column(
        children: [
          Text(
            '14 SPECIALISTS, ONE TEAM',
            style: TextStyle(
              color: context.colors.accentText.withValues(alpha: 0.95),
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 6),
          WordReveal(
            'What We Do',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: context.colors.text,
              fontSize: 28,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

/// Opens the centre character's Service screen. Takes the character's colour.
class _ViewPackagesButton extends StatelessWidget {
  const _ViewPackagesButton({required this.color, required this.onPressed});

  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final end = Color.lerp(color, ClicksoneColors.purple, 0.45)!;
    // The text sits in the middle of the gradient.
    final textColor = readableOn(Color.lerp(color, end, 0.5)!);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 700),
      width: double.infinity,
      height: 50,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(25),
        gradient: LinearGradient(colors: [color, end]),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.4),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(25),
          onTap: onPressed,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'View Packages',
                style: TextStyle(
                  color: textColor,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(width: 6),
              Icon(AppIcons.forward, color: textColor, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}
