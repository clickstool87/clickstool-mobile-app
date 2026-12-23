import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/api/api_client.dart';
import '../core/theme/app_colors.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/home/screens/home_screen.dart';
import '../home/clicksone_loading.dart';
import '../features/messages/data/firestore_notifications.dart';
import '../features/messages/data/messages_repository.dart';
import '../features/messages/models/app_notification.dart';
import '../features/messages/screens/messages_inbox_screen.dart';
import '../features/profile/data/profile_repository.dart';
import '../features/profile/screens/profile_screen.dart';
import '../features/services/data/services_data.dart';
import '../features/services/screens/services_screen.dart';
import '../shared/widgets/app_bottom_navigation.dart';
import '../shared/widgets/press_feedback.dart';

class MainShell extends StatefulWidget {
  const MainShell({
    this.initialIndex = 0,
    this.api,
    this.accessToken,
    this.authRepository,
    this.onSignOut,
    this.onDeleteAccount,
    super.key,
  });

  final int initialIndex;
  final ApiClient? api;
  final String? accessToken;

  /// Passed to Settings for Change Password and Logout.
  final AuthRepository? authRepository;
  final Future<void> Function()? onSignOut;

  /// Deletes the account everywhere and signs out (Settings).
  final Future<void> Function({String? password})? onDeleteAccount;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell>
    with SingleTickerProviderStateMixin {
  late int _current = widget.initialIndex;

  /// The ClicksOne loading screen shows until Home's island is ready (on a
  /// phone, when the app opens on Home).
  late bool _islandLoading =
      HomeScreen.islandSupported && widget.initialIndex == 0;

  /// Kept on screen only while showing or fading out: its rings stop once
  /// it is taken away.
  late bool _islandOverlay = _islandLoading;

  /// The tab sliding in, while a switch is under way.
  int? _target;

  /// 0 = only [_current] shows, 1 = [_target] has fully slid in.
  late final AnimationController _slide = AnimationController(vsync: this);

  double _dragged = 0;
  bool _dragging = false;

  static const _tabCount = 4;
  static const _tapDuration = Duration(milliseconds: 520);

  /// Unread messages from the team, for the badge on the Messages tab.
  final _unread = ValueNotifier<int>(0);
  MessagesRepository? _unreadSource;
  StreamSubscription<void>? _unreadChanges;

  @override
  void initState() {
    super.initState();
    // The bell shows the user's Firestore notifications when signed in to
    // Firebase; otherwise the labelled sample ones stay.
    FirestoreNotifications.start(appNotifications);
    _watchUnread();
    // Decode the 14 character pictures shortly after start, so Services
    // opens at once instead of decoding them while the tab slides in.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future<void>.delayed(const Duration(milliseconds: 800), () {
        if (!mounted) return;
        for (final service in servicesData) {
          final image = service.characterImage;
          if (image != null) {
            unawaited(
              precacheImage(AssetImage(image), context).catchError((_) {}),
            );
          }
        }
      });
    });
  }

  @override
  void didUpdateWidget(MainShell old) {
    super.didUpdateWidget(old);
    if (old.accessToken != widget.accessToken || old.api != widget.api) {
      _watchUnread();
    }
  }

  @override
  void dispose() {
    _unreadChanges?.cancel();
    _unread.dispose();
    _slide.dispose();
    super.dispose();
  }

  /// Counts the signed-in user's unread chats now and whenever they change
  /// (a team reply arrives live from Firestore).
  void _watchUnread() {
    _unreadChanges?.cancel();
    final api = widget.api;
    final token = widget.accessToken;
    if (api == null || token == null) {
      _unreadSource = null;
      _unread.value = 0;
      return;
    }
    final source = _unreadSource = MessagesRepository.forSession(api, token);
    _unreadChanges = source.changes.listen((_) => _countUnread());
    _countUnread();
  }

  Future<void> _countUnread() async {
    final source = _unreadSource;
    if (source == null) return;
    try {
      final chats = await source.list();
      if (!mounted || !identical(source, _unreadSource)) return;
      _unread.value = chats.fold(0, (sum, chat) => sum + chat.unreadCount);
    } on Exception {
      // Offline: keep the last count.
    }
  }

  bool get _still => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// Which way the screens move: 1 when the new tab comes from the right.
  double get _direction {
    final target = _target;
    if (target == null) return 1;
    return target > _current ? 1 : -1;
  }

  void _settle() {
    unawaited(_countUnread());
    if (_target == null) return;
    setState(() {
      if (_slide.value >= 0.5) _current = _target!;
      _target = null;
      _slide.value = 0;
    });
  }

  Future<void> _selectTab(int index) async {
    if (_target != null) _settle();
    if (index == _current) return;
    if (_still) {
      setState(() => _current = index);
      return;
    }
    setState(() => _target = index);
    await _slide.animateTo(
      1,
      duration: _tapDuration,
      curve: Curves.easeInOutCubicEmphasized,
    );
    if (mounted) _settle();
  }

  void _onDragStart(DragStartDetails details) {
    if (_target != null) _settle();
    _dragging = true;
    _dragged = 0;
  }

  void _onDragUpdate(DragUpdateDetails details) {
    if (!_dragging || _still) return;
    final width = context.size?.width ?? 1;
    _dragged += details.delta.dx;
    // Dragging left brings in the tab on the right, and the other way round.
    final next = _current + (_dragged < 0 ? 1 : -1);
    if (next < 0 || next >= _tabCount) {
      if (_target != null) setState(() => _target = null);
      _slide.value = 0;
      return;
    }
    if (_target != next) setState(() => _target = next);
    _slide.value = (_dragged.abs() / width).clamp(0.0, 1.0);
  }

  Future<void> _onDragEnd(DragEndDetails details) async {
    if (!_dragging) return;
    _dragging = false;
    if (_target == null) return;
    final velocity = details.primaryVelocity ?? 0;
    // A quick flick towards the new tab, or most of the way: go. Otherwise
    // spring back.
    final flick = velocity * -_direction > 450;
    final go = flick || (_slide.value > 0.35 && velocity * _direction < 450);
    final remaining = go ? 1 - _slide.value : _slide.value;
    await _slide.animateTo(
      go ? 1 : 0,
      duration: Duration(milliseconds: (140 + 320 * remaining).round()),
      curve: Curves.easeOutCubic,
    );
    if (!mounted) return;
    if (go) {
      selectHaptic();
      _settle();
    } else {
      setState(() => _target = null);
    }
  }

  /// One tab in the sliding stack. The tab leaving drifts back slower than
  /// the finger, shrinks and dims; the tab arriving slides over it with
  /// rounded corners and a shadow on its leading edge.
  Widget _tab(int i, Widget tab) {
    final arriving = i == _target;
    final leaving = i == _current && _target != null;
    final showing = i == _current || arriving;
    return KeyedSubtree(
      key: ValueKey('tab-$i'),
      child: Offstage(
        offstage: !showing,
        child: TickerMode(
          // Pause animations on tabs that are not showing.
          enabled: showing,
          child: AnimatedBuilder(
            animation: _slide,
            child: tab,
            // The same widgets every time, whether the tab is arriving,
            // leaving or just showing; only their values change. Swapping
            // them would rebuild the whole tab and replay its animations.
            builder: (context, child) {
              final p = _slide.value;
              final width = MediaQuery.sizeOf(context).width;
              final direction = _direction;
              final dx = leaving
                  ? -direction * width * 0.32 * p
                  : arriving
                  ? direction * width * (1 - p)
                  : 0.0;
              final corner = Radius.circular(arriving ? 28 * (1 - p) : 0);
              final shadow = arriving ? 0.28 * (1 - p) : 0.0;
              final dim = leaving ? 0.32 * p : 0.0;
              return Transform.translate(
                offset: Offset(dx, 0),
                child: Transform.scale(
                  scale: leaving ? 1 - 0.08 * p : 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      boxShadow: [
                        if (shadow > 0)
                          BoxShadow(
                            color: Colors.black.withValues(alpha: shadow),
                            blurRadius: 32,
                          ),
                      ],
                    ),
                    child: ClipRRect(
                      clipBehavior: arriving ? Clip.antiAlias : Clip.none,
                      borderRadius: direction > 0
                          ? BorderRadius.horizontal(left: corner)
                          : BorderRadius.horizontal(right: corner),
                      child: Stack(
                        fit: StackFit.passthrough,
                        children: [
                          child!,
                          Positioned.fill(
                            child: IgnorePointer(
                              child: ColoredBox(
                                color: Colors.black.withValues(alpha: dim),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final messages = widget.api != null && widget.accessToken != null
        ? MessagesRepository.forSession(widget.api!, widget.accessToken!)
        : null;
    MessagesRepository.current = messages;
    final profile = widget.api != null && widget.accessToken != null
        ? ProfileRepository(widget.api!, widget.accessToken!)
        : null;
    final tabs = [
      HomeScreen(
        profileRepository: profile,
        messagesRepository: messages,
        onIslandReady: () {
          if (!mounted || !_islandLoading) return;
          setState(() => _islandLoading = false);
          // After its 450 ms fade.
          Future<void>.delayed(const Duration(milliseconds: 700), () {
            if (mounted) setState(() => _islandOverlay = false);
          });
        },
      ),
      const ServicesScreen(),
      MessagesInboxScreen(repository: messages),
      ProfileScreen(
        repository: profile,
        authRepository: widget.authRepository,
        messagesRepository: messages,
        onSignOut: widget.onSignOut,
        onDeleteAccount: widget.onDeleteAccount,
      ),
    ];
    // Hidden tabs first, then the one leaving, then the one arriving on top.
    final order = [
      for (var i = 0; i < tabs.length; i++)
        if (i != _current && i != _target) i,
      _current,
      ?_target,
    ];
    final shell = Scaffold(
      // Behind the nav bar and home indicator.
      backgroundColor: context.colors.surface,
      // Status bar icons follow light/dark mode; a tab such as Services can
      // still ask for light icons with its own region.
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: context.colors.statusBar,
        child: ColoredBox(
          color: Colors.black,
          child: GestureDetector(
            // Swipe left or right anywhere a list or carousel does not use
            // the drag itself, to move to the next or previous tab.
            onHorizontalDragStart: _onDragStart,
            onHorizontalDragUpdate: _onDragUpdate,
            onHorizontalDragEnd: _onDragEnd,
            onHorizontalDragCancel: () => _onDragEnd(DragEndDetails()),
            child: Stack(
              fit: StackFit.expand,
              children: [for (final i in order) _tab(i, tabs[i])],
            ),
          ),
        ),
      ),
      bottomNavigationBar: AnimatedBuilder(
        animation: _slide,
        builder: (context, _) {
          final target = _target;
          final position = target == null
              ? _current.toDouble()
              : _current + (target - _current) * _slide.value;
          return ValueListenableBuilder<int>(
            valueListenable: _unread,
            builder: (context, unread, _) => AppBottomNavigation(
              messagesUnread: unread,
              currentIndex: target != null && _slide.value > 0.5
                  ? target
                  : _current,
              position: position,
              onSelected: _selectTab,
            ),
          );
        },
      ),
    );
    // The ClicksOne loading screen covers the whole app until Apex's
    // island on Home is ready, then fades out (version 2 Apex package).
    // Always the same Stack, so taking the overlay away never rebuilds the
    // app (or reloads the island).
    return Stack(
      fit: StackFit.expand,
      children: [
        shell,
        if (_islandOverlay)
          Positioned.fill(child: ClicksOneLoading(visible: _islandLoading)),
      ],
    );
  }
}
