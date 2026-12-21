import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/api/api_client.dart';
import '../core/theme/app_colors.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/home/screens/home_screen.dart';
import '../features/messages/data/firestore_notifications.dart';
import '../features/messages/data/messages_repository.dart';
import '../features/messages/models/app_notification.dart';
import '../features/messages/screens/messages_inbox_screen.dart';
import '../features/profile/data/profile_repository.dart';
import '../features/profile/screens/profile_screen.dart';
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
    super.key,
  });

  final int initialIndex;
  final ApiClient? api;
  final String? accessToken;

  /// Passed to Settings for Change Password and Logout.
  final AuthRepository? authRepository;
  final Future<void> Function()? onSignOut;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell>
    with SingleTickerProviderStateMixin {
  late int _current = widget.initialIndex;

  /// The tab sliding in, while a switch is under way.
  int? _target;

  /// 0 = only [_current] shows, 1 = [_target] has fully slid in.
  late final AnimationController _slide = AnimationController(vsync: this);

  double _dragged = 0;
  bool _dragging = false;

  static const _tabCount = 4;
  static const _tapDuration = Duration(milliseconds: 520);

  @override
  void initState() {
    super.initState();
    // The bell shows the user's Firestore notifications when signed in to
    // Firebase; otherwise the labelled sample ones stay.
    FirestoreNotifications.start(appNotifications);
  }

  @override
  void dispose() {
    _slide.dispose();
    super.dispose();
  }

  bool get _still => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// Which way the screens move: 1 when the new tab comes from the right.
  double get _direction {
    final target = _target;
    if (target == null) return 1;
    return target > _current ? 1 : -1;
  }

  void _settle() {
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
            builder: (context, child) {
              final p = _slide.value;
              final width = MediaQuery.sizeOf(context).width;
              final direction = _direction;
              if (leaving) {
                return Transform.translate(
                  offset: Offset(-direction * width * 0.32 * p, 0),
                  child: Transform.scale(
                    scale: 1 - 0.08 * p,
                    child: Stack(
                      fit: StackFit.passthrough,
                      children: [
                        child!,
                        Positioned.fill(
                          child: IgnorePointer(
                            child: ColoredBox(
                              color: Colors.black.withValues(alpha: 0.32 * p),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }
              if (arriving) {
                final corner = Radius.circular(28 * (1 - p));
                return Transform.translate(
                  offset: Offset(direction * width * (1 - p), 0),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.28 * (1 - p)),
                          blurRadius: 32,
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: direction > 0
                          ? BorderRadius.horizontal(left: corner)
                          : BorderRadius.horizontal(right: corner),
                      child: child,
                    ),
                  ),
                );
              }
              return child!;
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
      HomeScreen(profileRepository: profile, messagesRepository: messages),
      const ServicesScreen(),
      MessagesInboxScreen(repository: messages),
      ProfileScreen(
        repository: profile,
        authRepository: widget.authRepository,
        messagesRepository: messages,
        onSignOut: widget.onSignOut,
      ),
    ];
    // Hidden tabs first, then the one leaving, then the one arriving on top.
    final order = [
      for (var i = 0; i < tabs.length; i++)
        if (i != _current && i != _target) i,
      _current,
      ?_target,
    ];
    return Scaffold(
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
          return AppBottomNavigation(
            currentIndex: target != null && _slide.value > 0.5
                ? target
                : _current,
            position: position,
            onSelected: _selectTab,
          );
        },
      ),
    );
  }
}
