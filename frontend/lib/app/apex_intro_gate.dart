import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';

/// The first eligible guest start can open the usual sign-in route.
class ApexIntroGate extends StatefulWidget {
  const ApexIntroGate({
    required this.welcome,
    required this.signIn,
    this.claimFirstOpen,
    this.createController,
    this.playbackOrder,
    super.key,
  });

  final Widget welcome;
  final Widget signIn;

  @visibleForTesting
  final Future<bool> Function()? claimFirstOpen;

  /// Builds the player for one bundled asset path.
  @visibleForTesting
  final ApexIntroController Function(String asset)? createController;

  /// The asset paths to try, best first.
  @visibleForTesting
  final Future<List<String>> Function()? playbackOrder;

  static const background = Color(0xFF0A0713);
  static const preferenceKey = 'clicksone.apex.intro.seen';

  @override
  State<ApexIntroGate> createState() => _ApexIntroGateState();
}

class ApexIntroController extends VideoPlayerController {
  /// Plays one bundled asset; [dataSource] is its asset path.
  ApexIntroController([super.dataSource = fullHdAsset]) : super.asset();

  /// 1080x1920 48 fps master.
  static const fullHdAsset = 'assets/intro/clicksone_apex.mp4';

  /// 720x1280 30 fps cut of the same sequence for weaker H.264 decoders
  /// (including the Android emulator).
  static const compatibleAsset = 'assets/intro/clicksone_apex_compatible.mp4';

  static const _audio = MethodChannel('clicksone.apex_intro/audio');
  static const _video = MethodChannel('clicksone.apex_intro/video');

  /// Assets to try, best first. Android skips the Full HD master when no
  /// hardware decoder reports support for it; any failure still falls back.
  static Future<List<String>> playbackOrder() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final fullHd = await _video.invokeMethod<bool>('supportsFullHd');
        if (fullHd == false) return const [compatibleAsset];
      } on Object {
        // Unknown support: try the master first, then the compatible cut.
      }
    }
    return const [fullHdAsset, compatibleAsset];
  }

  Future<void>? _audioCapture;
  bool _disposing = false;

  @override
  Future<void> initialize() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      await (_audioCapture = _audio.invokeMethod<void>('capture'));
    }
    if (_disposing) return;
    await super.initialize();
    // AVPlayer's plugin normally uses a category that ignores silent mode.
    if (_audioCapture != null && !_disposing) {
      await _audio.invokeMethod<void>('respectSilentSwitch');
    }
  }

  @override
  Future<void> dispose() async {
    _disposing = true;
    try {
      await super.dispose();
    } finally {
      final capture = _audioCapture;
      if (capture != null) {
        await capture;
        await _audio.invokeMethod<void>('restore');
      }
    }
  }

  Widget buildSurface() => VideoPlayer(this);
}

enum _IntroPhase { checking, playing, handingOff, welcome }

class _ApexIntroGateState extends State<ApexIntroGate>
    with WidgetsBindingObserver {
  _IntroPhase _phase = _IntroPhase.checking;
  ApexIntroController? _player;
  List<String> _fallbacks = const [];
  Timer? _timeout;
  Timer? _watchdog;
  Duration _lastPosition = Duration.zero;
  int _stalledTicks = 0;
  bool _started = false;
  bool _presenting = false;
  bool _ready = false;
  bool _surfaceAttached = false;
  bool _showFrame = false;
  bool _muted = false;
  bool _pushedSignIn = false;

  bool get _isMobile =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  bool get _foreground =>
      WidgetsBinding.instance.lifecycleState == null ||
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_phase == _IntroPhase.welcome || _phase == _IntroPhase.handingOff) {
      return;
    }
    if ((!_isMobile && widget.createController == null) ||
        ModalRoute.isCurrentOf(context) == false) {
      // A deep link already has a destination. Leave that route in control.
      _phase = _IntroPhase.welcome;
      _releasePlayer();
      _restorePresentation();
      return;
    }
    if (_foreground) _start();
  }

  void _start() {
    if (_started || _phase != _IntroPhase.checking) return;
    _started = true;
    unawaited(_open());
  }

  Future<bool> _claimFirstOpen() async {
    const preview = bool.fromEnvironment('APEX_INTRO_PREVIEW');
    if (kDebugMode && preview) return true;

    final preferences = SharedPreferencesAsync();
    final seen = await preferences.getBool(ApexIntroGate.preferenceKey);
    if (seen == true || !mounted || _phase != _IntroPhase.checking) {
      return false;
    }
    // Record the attempt before playback so Skip and interruptions count.
    await preferences.setBool(ApexIntroGate.preferenceKey, true);
    return true;
  }

  Future<void> _open() async {
    try {
      final first = await (widget.claimFirstOpen ?? _claimFirstOpen)().timeout(
        const Duration(seconds: 2),
      );
      if (!mounted || _phase != _IntroPhase.checking) return;
      if (!first) {
        setState(() => _phase = _IntroPhase.welcome);
        return;
      }
      if (MediaQuery.disableAnimationsOf(context) || !_foreground) {
        _finish(discardVideo: true);
        return;
      }

      setState(() => _phase = _IntroPhase.playing);
      _armStartupDeadline();
      final assets =
          await (widget.playbackOrder ?? ApexIntroController.playbackOrder)()
              .timeout(const Duration(seconds: 2), onTimeout: () => _allAssets);
      if (!mounted || _phase != _IntroPhase.playing) return;
      if (widget.createController == null) await _enterPresentation();
      await _playFirstWorking(assets);
    } on Object catch (error) {
      debugPrint('Apex intro unavailable: ${error.runtimeType}');
      if (!mounted) return;
      if (_phase == _IntroPhase.playing) {
        _finish(discardVideo: true);
      } else if (_phase == _IntroPhase.checking) {
        setState(() => _phase = _IntroPhase.welcome);
      }
    }
  }

  static const _allAssets = [
    ApexIntroController.fullHdAsset,
    ApexIntroController.compatibleAsset,
  ];

  bool get _playing => mounted && _phase == _IntroPhase.playing;

  void _armStartupDeadline() {
    _timeout?.cancel();
    _timeout = Timer(
      const Duration(seconds: 6),
      () => _finish(discardVideo: true),
    );
  }

  /// Opens each asset in turn until one initializes; with none, hands off.
  Future<void> _playFirstWorking(List<String> assets, {Duration? from}) async {
    for (var i = 0; i < assets.length; i++) {
      if (!_playing) return;
      _armStartupDeadline();
      final create = widget.createController ?? ApexIntroController.new;
      final player = create(assets[i]);
      _player = player;
      _fallbacks = assets.sublist(i + 1);
      try {
        await player.initialize();
        if (player.value.hasError || !player.value.isInitialized) {
          throw StateError('Intro asset did not open');
        }
      } on Object catch (error) {
        debugPrint('Apex intro ${assets[i]} unavailable: ${error.runtimeType}');
        // Skip, backgrounding or the deadline already released this player.
        if (!_playing || _player != player) return;
        _player = null;
        await _disposeNow(player);
        continue;
      }
      if (!_playing || _player != player) return;
      player.addListener(_videoChanged);
      if (_muted) await player.setVolume(0.0);
      if (from != null && from > Duration.zero) await player.seekTo(from);
      if (!_playing || _player != player) return;
      setState(() => _ready = true);

      // Attach the native surface before starting the embedded sound.
      await WidgetsBinding.instance.endOfFrame;
      if (!_playing || _player != player) return;
      _timeout?.cancel();
      final remaining = player.value.duration - (from ?? Duration.zero);
      _timeout = Timer(
        remaining + const Duration(seconds: 5),
        () => _finish(discardVideo: true),
      );
      _surfaceAttached = true;
      _watchProgress(player);
      await _playIfForeground();
      return;
    }
    if (_playing) _finish(discardVideo: true);
  }

  /// Some decoders accept a stream they cannot keep up with: the position
  /// stops advancing and completion never arrives. Two seconds without
  /// progress ends the film near its end, else moves on to the next asset.
  void _watchProgress(ApexIntroController player) {
    _watchdog?.cancel();
    _stalledTicks = 0;
    _lastPosition = player.value.position;
    _watchdog = Timer.periodic(
      const Duration(milliseconds: 500),
      (_) => _checkProgress(player),
    );
  }

  void _checkProgress(ApexIntroController player) {
    if (!_playing || _player != player) return;
    final value = player.value;
    if (!value.isPlaying || !_foreground || value.position > _lastPosition) {
      // Paused for a dialog or still moving: start counting again.
      _lastPosition = value.position;
      _stalledTicks = 0;
      return;
    }
    if (++_stalledTicks < 4) return;
    _watchdog?.cancel();
    debugPrint('Apex intro stalled at ${value.position}');
    if (value.duration - value.position <= const Duration(seconds: 1)) {
      _finish();
    } else if (_fallbacks.isNotEmpty) {
      unawaited(_fallBack(player));
    } else {
      _finish(discardVideo: true);
    }
  }

  /// A decoder error after opening: continue with the next asset, if any.
  Future<void> _fallBack(ApexIntroController failed) async {
    final next = _fallbacks;
    final resumeAt = failed.value.position;
    _watchdog?.cancel();
    failed.removeListener(_videoChanged);
    _player = null;
    _fallbacks = const [];
    setState(() {
      _ready = false;
      _surfaceAttached = false;
      _showFrame = false;
    });
    await _disposeNow(failed);
    await _playFirstWorking(next, from: resumeAt);
  }

  Future<void> _disposeNow(ApexIntroController player) async {
    try {
      await player.dispose();
    } on Object catch (error) {
      debugPrint('Apex player disposal: ${error.runtimeType}');
    }
  }

  Future<void> _enterPresentation() async {
    _presenting = true;
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    if (!mounted || _phase != _IntroPhase.playing) return;
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      await SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.manual,
        overlays: [],
      );
    }
  }

  Future<void> _playIfForeground() async {
    if (!_surfaceAttached || _phase != _IntroPhase.playing || !_foreground) {
      return;
    }
    try {
      await _player?.play();
    } on Object {
      if (_phase == _IntroPhase.playing) _finish(discardVideo: true);
    }
  }

  void _restorePresentation() {
    if (!_presenting) return;
    _presenting = false;
    unawaited(_restoreSystemUi());
  }

  Future<void> _restoreSystemUi() async {
    try {
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      }
    } on PlatformException {
      // The platform may have detached while leaving the intro.
    } finally {
      try {
        await SystemChrome.setPreferredOrientations([]);
      } on PlatformException {
        // Native orientation defaults apply on the next attach.
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_phase == _IntroPhase.handingOff) {
        _scheduleSignIn();
      } else if (_phase == _IntroPhase.playing) {
        unawaited(_playIfForeground());
      } else {
        _start();
      }
    } else if (_phase == _IntroPhase.playing) {
      if (state == AppLifecycleState.inactive) {
        // Transient focus loss does not mean the application went away.
        final player = _player;
        if (_surfaceAttached && player != null) unawaited(_pause(player));
      } else {
        _finish(discardVideo: true);
      }
    }
  }

  void _videoChanged() {
    final player = _player;
    if (_phase != _IntroPhase.playing || player == null) return;
    final value = player.value;
    if (value.hasError && _fallbacks.isNotEmpty) {
      unawaited(_fallBack(player));
    } else if (value.hasError || value.isCompleted) {
      _finish(discardVideo: value.hasError);
    } else if (!_showFrame && value.position > Duration.zero) {
      setState(() => _showFrame = true);
    }
  }

  Future<void> _toggleMute() async {
    final player = _player;
    if (player == null || !_showFrame || _phase != _IntroPhase.playing) return;
    setState(() => _muted = !_muted);
    try {
      await player.setVolume(_muted ? 0 : 1);
    } on Object {
      if (_phase == _IntroPhase.playing) _finish(discardVideo: true);
    }
  }

  void _finish({bool discardVideo = false}) {
    if (!mounted ||
        _phase == _IntroPhase.handingOff ||
        _phase == _IntroPhase.welcome) {
      return;
    }
    setState(() => _phase = _IntroPhase.handingOff);
    _timeout?.cancel();
    _watchdog?.cancel();
    _restorePresentation();

    final player = _player;
    if (discardVideo || player == null || !_ready) {
      _releasePlayer();
    } else {
      unawaited(_pause(player));
    }
    _scheduleSignIn();
  }

  Future<void> _pause(ApexIntroController player) async {
    try {
      await player.pause();
    } on Object {
      // Route cleanup releases the native player even when pause fails.
    }
  }

  void _scheduleSignIn() {
    if (!_foreground || _pushedSignIn) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_foreground || _pushedSignIn) return;
      if (ModalRoute.isCurrentOf(context) != true) {
        _showWelcome();
        return;
      }
      _pushedSignIn = true;
      final duration = MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 240);
      final route = PageRouteBuilder<void>(
        transitionDuration: duration,
        reverseTransitionDuration: duration,
        pageBuilder: (_, _, _) => widget.signIn,
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      );
      // SignInScreen pops its route when authentication succeeds.
      final closed = Navigator.of(context).push<void>(route);
      final animation = route.animation;
      void onTransition(AnimationStatus status) {
        if (status == AnimationStatus.completed) {
          animation?.removeStatusListener(onTransition);
          if (mounted) _showWelcome();
        }
      }

      if (animation != null && !animation.isCompleted) {
        animation.addStatusListener(onTransition);
      } else {
        _showWelcome();
      }
      unawaited(
        closed.whenComplete(() {
          animation?.removeStatusListener(onTransition);
          if (mounted && _phase == _IntroPhase.handingOff) _showWelcome();
        }),
      );
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _showWelcome() {
    setState(() => _phase = _IntroPhase.welcome);
    _releasePlayer();
  }

  void _releasePlayer() {
    _timeout?.cancel();
    _watchdog?.cancel();
    final player = _player;
    _player = null;
    _fallbacks = const [];
    if (player == null) return;
    player.removeListener(_videoChanged);
    // Completion can arrive inside the player's ChangeNotifier callback.
    unawaited(
      Future<void>.microtask(() async {
        try {
          await player.dispose();
        } on Object catch (error) {
          debugPrint('Apex player disposal: ${error.runtimeType}');
        }
      }),
    );
  }

  Widget _glassControl(Widget button) => ClipRRect(
    borderRadius: BorderRadius.circular(24),
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
      child: button,
    ),
  );

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _phase = _IntroPhase.welcome;
    _releasePlayer();
    _restorePresentation();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_phase == _IntroPhase.welcome) return widget.welcome;
    final player = _player;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _phase == _IntroPhase.playing) _finish();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Material(
          color: ApexIntroGate.background,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (_ready && player != null)
                Center(
                  child: AspectRatio(
                    aspectRatio: player.value.aspectRatio,
                    child: AnimatedOpacity(
                      opacity: _showFrame ? 1 : 0,
                      duration: const Duration(milliseconds: 120),
                      child: player.buildSurface(),
                    ),
                  ),
                ),
              if (_phase == _IntroPhase.playing)
                SafeArea(
                  minimum: const EdgeInsets.all(16),
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Row(
                      children: [
                        if (_showFrame)
                          _glassControl(
                            IconButton(
                              tooltip: _muted ? 'Unmute intro' : 'Mute intro',
                              onPressed: _toggleMute,
                              style: IconButton.styleFrom(
                                backgroundColor: const Color(0x9919112A),
                                foregroundColor: Colors.white,
                                side: const BorderSide(
                                  color: Color(0x55FFFFFF),
                                ),
                                minimumSize: const Size.square(48),
                              ),
                              icon: Icon(
                                _muted
                                    ? Icons.volume_off_rounded
                                    : Icons.volume_up_rounded,
                              ),
                            ),
                          ),
                        const Spacer(),
                        _glassControl(
                          TextButton(
                            onPressed: _finish,
                            style: TextButton.styleFrom(
                              backgroundColor: const Color(0x9919112A),
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Color(0x55FFFFFF)),
                              minimumSize: const Size(72, 48),
                            ),
                            child: const Text('Skip'),
                          ),
                        ),
                      ],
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
