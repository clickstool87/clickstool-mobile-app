import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/page_transitions.dart';
import '../../../shared/widgets/motion.dart';
import '../../messages/data/messages_repository.dart';
import '../../messages/widgets/notification_bell.dart';
import '../../profile/data/profile_repository.dart';
import '../../services/data/services_data.dart';
import '../../services/models/service_model.dart';
import '../../services/screens/service_detail_screen.dart';
import '../services/assistant_service.dart';
import '../../../home/apex_scene.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    this.profileRepository,
    this.messagesRepository,
    this.now,
    this.onIslandReady,
    super.key,
  });

  final ProfileRepository? profileRepository;

  /// Apex's island is showing (or could not start, or 12 seconds passed):
  /// the app hides the ClicksOne loading screen.
  final VoidCallback? onIslandReady;

  /// Lets the bell's message notifications open the live Clicks Team chat.
  final MessagesRepository? messagesRepository;

  /// Clock for the greeting; tests pass a fixed time.
  final DateTime Function()? now;

  /// Apex's island is a phone WebView: none in widget tests or on desktop.
  static final bool islandSupported = Platform.isAndroid || Platform.isIOS;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _scroll = ScrollController();
  final _apex = ApexSceneController();
  final AssistantService _assistant = const LocalAssistantService();
  String? _firstName;
  bool _assistantOpen = false;
  bool _specialistDialogOpen = false;

  static bool get _islandSupported => HomeScreen.islandSupported;

  Timer? _islandLatest;
  bool _islandShown = false;

  /// Hides the loading screen once, whichever comes first: the island is
  /// ready, it failed, or 12 seconds passed.
  void _islandReady() {
    _islandLatest?.cancel();
    if (_islandShown) return;
    _islandShown = true;
    widget.onIslandReady?.call();
  }

  @override
  void initState() {
    super.initState();
    _loadGreeting();
    if (_islandSupported) {
      // Never keep anyone waiting longer than this.
      _islandLatest = Timer(const Duration(seconds: 12), _islandReady);
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => _islandReady());
    }
  }

  Future<void> _loadGreeting() async {
    final repository = widget.profileRepository;
    if (repository == null) return;
    try {
      final profile = await repository.fetch();
      final name = profile.name.trim();
      if (mounted && name.isNotEmpty) {
        setState(() => _firstName = name.split(RegExp(r'\s+')).first);
      }
    } on Exception {
      // The time-based greeting is available when the profile cannot load.
    }
  }

  String get _greeting {
    final hour = (widget.now ?? DateTime.now)().hour;
    final part = hour < 12
        ? 'Good morning'
        : hour < 17
        ? 'Good afternoon'
        : 'Good evening';
    return _firstName == null ? part : '$part, $_firstName';
  }

  Future<void> _openAssistant() async {
    if (_assistantOpen) return;
    _assistantOpen = true;
    if (_scroll.hasClients) _scroll.jumpTo(0);
    try {
      await _apex.openAI();
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        requestFocus: false,
        useSafeArea: true,
        backgroundColor: context.colors.surface,
        barrierColor: Colors.black26,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (_) => _AssistantSheet(apex: _apex, service: _assistant),
      );
    } finally {
      await _apex.closeAI();
      _assistantOpen = false;
    }
  }

  /// The specialist's card flies out of their tile ([from]) to the middle
  /// of the screen while the page behind blurs.
  Future<void> _openSpecialist(
    HomeSpecialist specialist,
    BuildContext from,
  ) async {
    if (_specialistDialogOpen) return;
    _specialistDialogOpen = true;
    final service = servicesData.firstWhere(
      (item) => item.characterName == specialist.name,
    );
    final tile = from.findRenderObject();
    final screen = MediaQuery.sizeOf(context);
    final start = tile is RenderBox && tile.hasSize
        ? tile.localToGlobal(tile.size.center(Offset.zero)) -
              screen.center(Offset.zero)
        : Offset.zero;
    final still = AppMotion.reduced(context);
    try {
      await showGeneralDialog<void>(
        context: context,
        barrierDismissible: true,
        barrierLabel: 'Close ${specialist.name} services',
        barrierColor: Colors.transparent,
        transitionDuration: Duration(milliseconds: still ? 150 : 520),
        transitionBuilder: (context, animation, secondaryAnimation, child) =>
            child,
        pageBuilder: (context, animation, secondaryAnimation) {
          final fly = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutBack,
            reverseCurve: Curves.easeInCubic,
          );
          return Stack(
            fit: StackFit.expand,
            children: [
              AnimatedBuilder(
                animation: animation,
                builder: (context, _) => BackdropFilter(
                  filter: ui.ImageFilter.blur(
                    sigmaX: 12 * animation.value,
                    sigmaY: 12 * animation.value,
                  ),
                  child: ColoredBox(
                    color: Colors.black.withValues(
                      alpha: 0.26 * animation.value,
                    ),
                  ),
                ),
              ),
              Center(
                child: AnimatedBuilder(
                  animation: fly,
                  builder: (context, child) {
                    final t = still ? 1.0 : fly.value;
                    return Opacity(
                      opacity: animation.value.clamp(0.0, 1.0),
                      child: Transform.translate(
                        offset: start * (1 - t),
                        child: Transform.rotate(
                          angle: 0.25 * (1 - t),
                          child: Transform.scale(
                            scale: 0.15 + 0.85 * t,
                            child: child,
                          ),
                        ),
                      ),
                    );
                  },
                  child: _SpecialistPopup(
                    specialist: specialist,
                    service: service,
                    videoAsset: videoAssetFor(specialist),
                    onOpenServices: (button) {
                      // The Service page grows out of the button.
                      final route = expandRoute<void>(
                        button,
                        (_) => ServiceDetailScreen(service: service),
                      );
                      Navigator.of(context).pop();
                      Navigator.of(this.context).push(route);
                    },
                  ),
                ),
              ),
            ],
          );
        },
      );
    } finally {
      _specialistDialogOpen = false;
    }
  }

  @override
  void dispose() {
    _islandLatest?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: dark
            ? context.colors.background
            : const Color(0xFFF5F3FF),
        body: LayoutBuilder(
          builder: (context, viewport) {
            // Leave room for the header and both portrait rows on short phones.
            final topInset = MediaQuery.paddingOf(context).top;
            final sceneHeight = math.min(
              (viewport.maxWidth * 1.06).clamp(260.0, 430.0).toDouble(),
              math.max(230.0, viewport.maxHeight - topInset - 296),
            );
            return ListView(
              controller: _scroll,
              padding: EdgeInsets.zero,
              children: [
                _HomeHeader(
                  greeting: _greeting,
                  messagesRepository: widget.messagesRepository,
                ),
                SizedBox(
                  key: const ValueKey('home-island'),
                  height: sceneHeight,
                  child: _islandSupported
                      ? ApexScene(
                          controller: _apex,
                          onReady: _islandReady,
                          onFailed: _islandReady,
                        )
                      : const ColoredBox(color: Color(0xFF1F1447)),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 14, 12, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FadeSlideIn(
                        index: 1,
                        child: OutlinedButton.icon(
                          key: const ValueKey('home-search'),
                          onPressed: _openAssistant,
                          style: OutlinedButton.styleFrom(
                            alignment: Alignment.centerLeft,
                            minimumSize: const Size.fromHeight(46),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            backgroundColor: context.colors.surface,
                            foregroundColor: context.colors.mutedText,
                            side: BorderSide(
                              color: dark
                                  ? context.colors.primarySoft
                                  : const Color(0xFFE2DCF3),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: Icon(
                            AppIcons.search,
                            size: 19,
                            color: context.colors.accentText,
                          ),
                          label: const Text('Search services…'),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Semantics(
                        header: true,
                        child: WordReveal(
                          'Specialists',
                          delay: const Duration(milliseconds: 200),
                          style: TextStyle(
                            color: context.colors.text,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      _SpecialistGrid(onTap: _openSpecialist),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({required this.greeting, this.messagesRepository});

  final String greeting;
  final MessagesRepository? messagesRepository;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: RadialGradient(
        center: Alignment(0.45, -0.7),
        radius: 1.35,
        colors: [Color(0xFF60449B), Color(0xFF3A2870), Color(0xFF1A1236)],
        stops: [0, 0.55, 1],
      ),
    ),
    child: SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 11, 14, 13),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WordReveal(
                    greeting,
                    maxLines: 1,
                    style: const TextStyle(
                      color: Color(0xFFD8D1F7),
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 3),
                  _SlideInFromLeft(
                    child: Image.asset(
                      'assets/brand/logo-full.png',
                      key: const ValueKey('home-wordmark'),
                      semanticLabel: 'ClicksOne',
                      height: 34,
                      alignment: Alignment.centerLeft,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.12),
              ),
              child: NotificationBell(messagesRepository: messagesRepository),
            ),
          ],
        ),
      ),
    ),
  );
}

class _SpecialistGrid extends StatelessWidget {
  const _SpecialistGrid({required this.onTap});

  final void Function(HomeSpecialist specialist, BuildContext tile) onTap;

  Widget _row(
    BuildContext context,
    List<HomeSpecialist> specialists,
    int rowIndex,
  ) {
    final lastRow = specialists.length < 5;
    return FadeSlideIn(
      index: 3 + rowIndex,
      child: Padding(
        key: ValueKey('specialist-row-$rowIndex'),
        padding: EdgeInsets.symmetric(horizontal: lastRow ? 10 : 0),
        child: Row(
          children: [
            for (final (i, specialist) in specialists.indexed)
              Expanded(
                child: _TilePop(
                  index: rowIndex * 5 + i,
                  child: _SpecialistTile(
                    specialist: specialist,
                    onTap: (tile) => onTap(specialist, tile),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    key: const ValueKey('home-specialists'),
    children: [
      _row(context, homeSpecialists.sublist(0, 5), 0),
      const SizedBox(height: 12),
      _row(context, homeSpecialists.sublist(5, 10), 1),
      const SizedBox(height: 12),
      _row(context, homeSpecialists.sublist(10), 2),
    ],
  );
}

class _SpecialistTile extends StatelessWidget {
  const _SpecialistTile({required this.specialist, required this.onTap});

  final HomeSpecialist specialist;
  final ValueChanged<BuildContext> onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: specialist.name,
    hint: 'Open ${specialist.name} services',
    child: InkWell(
      key: ValueKey('home-specialist-${specialist.name}'),
      onTap: () => onTap(context),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 48, maxHeight: 48),
              child: AspectRatio(
                aspectRatio: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: specialist.color, width: 2),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: ClipOval(
                      child: Image.asset(
                        specialist.asset,
                        fit: BoxFit.cover,
                        excludeFromSemantics: true,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              specialist.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.colors.text,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _SpecialistPopup extends StatefulWidget {
  const _SpecialistPopup({
    required this.specialist,
    required this.service,
    this.videoAsset,
    required this.onOpenServices,
  });

  final HomeSpecialist specialist;
  final ServiceModel service;
  final String? videoAsset;

  /// Gets the button, so the Service page can grow out of it.
  final ValueChanged<BuildContext> onOpenServices;

  @override
  State<_SpecialistPopup> createState() => _SpecialistPopupState();
}

class _SpecialistPopupState extends State<_SpecialistPopup> {
  VideoPlayerController? _videoController;
  bool _videoReady = false;
  bool _videoFailed = false;

  @override
  void initState() {
    super.initState();
    final asset = widget.videoAsset;
    if (asset != null) {
      final controller = VideoPlayerController.asset(asset);
      _videoController = controller;
      _prepareVideo(controller);
    }
  }

  Future<void> _prepareVideo(VideoPlayerController controller) async {
    try {
      await controller.initialize();
      if (!mounted) return;
      await controller.setLooping(false);
      await controller.play();
      if (mounted) setState(() => _videoReady = true);
    } catch (_) {
      if (mounted) setState(() => _videoFailed = true);
    }
  }

  @override
  void dispose() {
    final controller = _videoController;
    if (controller != null) {
      controller.pause();
      controller.dispose();
    }
    super.dispose();
  }

  Widget _artwork() {
    final controller = _videoController;
    final videoAvailable = controller != null && _videoReady && !_videoFailed;
    final videoLoading = controller != null && !_videoReady && !_videoFailed;
    final aspectRatio = videoAvailable && controller.value.aspectRatio > 0
        ? controller.value.aspectRatio
        : 2 / 3;
    // The character art is 2:3 and remains the fallback only when no assigned
    // video exists or video initialization fails. Do not show it while a clip
    // is loading: that briefly exposes the Services artwork before the video.
    final fallback = Image.asset(
      widget.service.characterImage!,
      fit: BoxFit.cover,
      alignment: Alignment.topCenter,
      semanticLabel: '${widget.specialist.name} artwork',
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 370),
        child: AspectRatio(
          aspectRatio: aspectRatio,
          child: videoAvailable
              ? VideoPlayer(controller)
              : videoLoading
              ? const ColoredBox(
                  color: Color(0xFF0F0A19),
                  child: Center(
                    child: SizedBox(
                      width: 28,
                      height: 28,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                )
              : Stack(fit: StackFit.expand, children: [fallback]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Material(
      color: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 300),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 24),
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
          decoration: BoxDecoration(
            color: const Color(0xFF1A0D24).withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: widget.specialist.color, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: widget.specialist.color.withValues(alpha: 0.35),
                blurRadius: 28,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Align(
                alignment: Alignment.topRight,
                child: IconButton(
                  tooltip: 'Close',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, color: Colors.white),
                ),
              ),
              _artwork(),
              const SizedBox(height: 8),
              Text(
                widget.service.title,
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.mutedText, fontSize: 13),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: Builder(
                  builder: (button) => FilledButton(
                    key: ValueKey('view-${widget.specialist.name}-services'),
                    onPressed: () => widget.onOpenServices(button),
                    style: FilledButton.styleFrom(
                      backgroundColor: widget.specialist.color,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                    child: Text('View ${widget.specialist.name} Services'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AssistantSheet extends StatefulWidget {
  const _AssistantSheet({required this.apex, required this.service});

  final ApexSceneController apex;
  final AssistantService service;

  @override
  State<_AssistantSheet> createState() => _AssistantSheetState();
}

class _AssistantSheetState extends State<_AssistantSheet> {
  static const _presets = [
    'I need a logo',
    'Redesign my app',
    'Instagram posts',
  ];

  final _question = TextEditingController();
  AssistantReply? _reply;
  bool _busy = false;

  @override
  void dispose() {
    _question.dispose();
    super.dispose();
  }

  Future<void> _send(String input) async {
    final question = input.trim();
    if (question.isEmpty || _busy) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    await widget.apex.thinking();
    final reply = await widget.service.answer(question);
    if (!mounted) return;
    await widget.apex.answer();
    if (!mounted) return;
    setState(() {
      _reply = reply;
      _busy = false;
      _question.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final reply = _reply;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.46,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const CircleAvatar(
                      radius: 17,
                      backgroundImage: AssetImage(
                        'assets/brand/apex-portrait.jpg',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Ask Apex',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Close'),
                    ),
                  ],
                ),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: context.colors.primarySoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Semantics(
                              liveRegion: true,
                              child: Text(
                                _busy
                                    ? 'Apex is thinking…'
                                    : reply?.text ??
                                          'Tell me what you need and I’ll match you with a specialist.',
                                style: TextStyle(color: context.colors.text),
                              ),
                            ),
                          ),
                        ),
                        if (!_busy)
                          Wrap(
                            spacing: 6,
                            children: [
                              if (reply == null)
                                for (final preset in _presets)
                                  ActionChip(
                                    label: Text(preset),
                                    onPressed: () => _send(preset),
                                  )
                              else
                                for (final specialist in reply.matches)
                                  Chip(
                                    avatar: CircleAvatar(
                                      backgroundImage: AssetImage(
                                        specialist.asset,
                                      ),
                                    ),
                                    label: Text(
                                      '${specialist.name} · ${specialist.skill}',
                                    ),
                                  ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _question,
                        onSubmitted: _send,
                        textInputAction: TextInputAction.send,
                        decoration: const InputDecoration(
                          hintText: 'Describe your project',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _busy ? null : () => _send(_question.text),
                      child: const Text('Ask'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The logo glides in from the left as Home opens.
class _SlideInFromLeft extends StatelessWidget {
  const _SlideInFromLeft({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduced(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(-40 * (1 - t), 0),
          child: child,
        ),
      ),
    );
  }
}

/// A specialist's portrait pops up out of nothing, one after another, with
/// a little spin, when Home first opens.
class _TilePop extends StatefulWidget {
  const _TilePop({required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  State<_TilePop> createState() => _TilePopState();
}

class _TilePopState extends State<_TilePop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 560),
  );
  Timer? _delay;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (AppMotion.reduced(context)) {
      _controller.value = 1;
    } else {
      _delay = Timer(
        Duration(milliseconds: 260 + 45 * widget.index),
        _controller.forward,
      );
    }
  }

  @override
  void dispose() {
    _delay?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    child: widget.child,
    builder: (context, child) {
      final t = Curves.easeOutBack.transform(_controller.value);
      return Opacity(
        opacity: _controller.value,
        child: Transform.rotate(
          angle: -0.5 * (1 - t),
          child: Transform.scale(scale: 0.3 + 0.7 * t, child: child),
        ),
      );
    },
  );
}
