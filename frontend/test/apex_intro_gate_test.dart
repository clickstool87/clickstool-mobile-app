import 'dart:async';

import 'package:clicksone_app/app/apex_intro_gate.dart';
import 'package:clicksone_app/app/session_gate.dart';
import 'package:clicksone_app/core/session/session_store.dart';
import 'package:clicksone_app/features/auth/screens/launch_screen.dart';
import 'package:clicksone_app/features/auth/screens/sign_in_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player/video_player.dart';

import 'settings_and_home_test.dart' show fakeApi, themed;

class _Clip extends ApexIntroController {
  _Clip({this.initialization, this.failToOpen = false, String? asset})
    : super(asset ?? ApexIntroController.fullHdAsset);

  final Future<void>? initialization;
  final bool failToOpen;
  final volumeChanges = <double>[];
  int starts = 0;
  bool released = false;
  bool paused = false;

  @override
  Future<void> initialize() async {
    if (initialization != null) await initialization;
    if (failToOpen) throw Exception('decoder unavailable');
    if (!released) {
      value = const VideoPlayerValue(
        duration: Duration(seconds: 8),
        size: Size(1080, 1920),
        isInitialized: true,
      );
    }
  }

  @override
  Future<void> play() async {
    starts++;
    value = value.copyWith(
      isPlaying: true,
      position: const Duration(milliseconds: 150),
    );
  }

  @override
  Future<void> pause() async {
    paused = true;
    value = value.copyWith(isPlaying: false);
  }

  @override
  Future<void> setVolume(double volume) async => volumeChanges.add(volume);

  @override
  Future<void> seekTo(Duration position) async {
    value = value.copyWith(position: position);
  }

  @override
  Future<void> dispose() async {
    released = true;
    await super.dispose();
  }

  @override
  Widget buildSurface() => const SizedBox.expand(key: ValueKey('film'));
}

const _film = ValueKey('film');

Future<void> _mount(
  WidgetTester tester,
  _Clip clip, {
  required Future<bool> Function() claim,
  bool reduceMotion = false,
  String? initialRoute,
  Map<String, _Clip>? clips,
  List<String>? order,
  List<String>? opened,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      initialRoute: initialRoute,
      routes: {'/reset-password': (_) => const Text('Reset destination')},
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: child!,
      ),
      home: ApexIntroGate(
        claimFirstOpen: claim,
        createController: (asset) {
          opened?.add(asset);
          return clips?[asset] ?? clip;
        },
        playbackOrder: () async =>
            order ?? const [ApexIntroController.fullHdAsset],
        welcome: const Text('Existing welcome'),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<bool> _firstOpen() async => true;

void main() {
  testWidgets(
    'first guest completes the whole cut and a later launch skips it',
    (tester) async {
      var seen = false;
      Future<bool> claim() async {
        if (seen) return false;
        seen = true;
        return true;
      }

      final clip = _Clip();
      await _mount(tester, clip, claim: claim);
      expect(clip.starts, 1);
      expect(clip.volumeChanges, isEmpty);
      expect(find.byKey(_film), findsOneWidget);

      await tester.tap(find.byTooltip('Mute intro'));
      await tester.pump();
      await tester.tap(find.byTooltip('Unmute intro'));
      await tester.pump();
      expect(clip.volumeChanges, [0, 1]);

      clip.value = clip.value.copyWith(
        position: const Duration(milliseconds: 7950),
      );
      await tester.pump();
      expect(find.text('Existing welcome'), findsNothing);
      clip.value = clip.value.copyWith(
        position: const Duration(seconds: 8),
        isCompleted: true,
      );
      await tester.pump();
      expect(find.text('Existing welcome'), findsOneWidget);
      expect(find.byKey(_film), findsNothing);
      expect(clip.released, isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
      final nextClip = _Clip();
      await _mount(tester, nextClip, claim: claim);
      expect(find.text('Existing welcome'), findsOneWidget);
      expect(nextClip.starts, 0);
      await nextClip.dispose();
    },
  );

  testWidgets(
    'Skip during initialization releases the player and opens welcome',
    (tester) async {
      final waiting = Completer<void>();
      final clip = _Clip(initialization: waiting.future);
      await _mount(tester, clip, claim: _firstOpen);
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
      waiting.complete();
      await tester.pumpAndSettle();
      expect(clip.starts, 0);
      expect(clip.released, isTrue);
      expect(find.text('Existing welcome'), findsOneWidget);
    },
  );

  testWidgets(
    'the film keeps its entire portrait composition on a tall phone',
    (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final clip = _Clip();
      await _mount(tester, clip, claim: _firstOpen);
      expect(tester.getSize(find.byKey(_film)), const Size(400, 400 * 16 / 9));
    },
  );

  testWidgets(
    'backgrounding disposes the player and restores welcome on resume',
    (tester) async {
      final clip = _Clip();
      await _mount(tester, clip, claim: _firstOpen);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pumpAndSettle();
      expect(clip.paused, isTrue);
      expect(clip.released, isFalse);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pumpAndSettle();
      expect(clip.released, isTrue);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('Existing welcome'), findsOneWidget);
      expect(clip.starts, 1);
    },
  );

  testWidgets('a decoder error still hands off to welcome', (tester) async {
    final clip = _Clip();
    await _mount(tester, clip, claim: _firstOpen);
    clip.value = const VideoPlayerValue.erroneous('decoder error');
    await tester.pumpAndSettle();
    expect(clip.released, isTrue);
    expect(find.text('Existing welcome'), findsOneWidget);
  });

  testWidgets('a startup deadline still hands off to welcome', (tester) async {
    final waiting = Completer<void>();
    final clip = _Clip(initialization: waiting.future);
    await _mount(tester, clip, claim: _firstOpen);
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
    expect(clip.released, isTrue);
    expect(find.text('Existing welcome'), findsOneWidget);
    waiting.complete();
    await tester.pumpAndSettle();
    expect(clip.starts, 0);
  });

  testWidgets('reduced motion opens welcome without playing the film', (
    tester,
  ) async {
    final clip = _Clip();
    await _mount(tester, clip, claim: _firstOpen, reduceMotion: true);
    expect(find.text('Existing welcome'), findsOneWidget);
    expect(clip.starts, 0);
    await clip.dispose();
  });

  testWidgets('a password reset route leaves the guest intro unclaimed', (
    tester,
  ) async {
    var claims = 0;
    final clip = _Clip();
    await _mount(
      tester,
      clip,
      initialRoute: '/reset-password',
      claim: () async {
        claims++;
        return true;
      },
    );
    expect(find.text('Reset destination'), findsOneWidget);
    expect(claims, 0);
    expect(clip.starts, 0);
    await clip.dispose();
  });

  group('720p fallback', () {
    const fullHd = ApexIntroController.fullHdAsset;
    const compatible = ApexIntroController.compatibleAsset;

    testWidgets('Android decoder probe picks the playback order', (
      tester,
    ) async {
      const channel = MethodChannel('clicksone.apex_intro/video');
      final messenger = tester.binding.defaultBinaryMessenger;
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      messenger.setMockMethodCallHandler(channel, (_) async => false);
      expect(await ApexIntroController.playbackOrder(), [compatible]);

      messenger.setMockMethodCallHandler(channel, (_) async => true);
      expect(await ApexIntroController.playbackOrder(), [fullHd, compatible]);

      messenger.setMockMethodCallHandler(
        channel,
        (_) async => throw PlatformException(code: 'probe'),
      );
      expect(await ApexIntroController.playbackOrder(), [fullHd, compatible]);
    });

    testWidgets('a Full HD clip that fails to open retries the 720p cut', (
      tester,
    ) async {
      final master = _Clip(asset: fullHd, failToOpen: true);
      final cut = _Clip(asset: compatible);
      final opened = <String>[];
      await _mount(
        tester,
        master,
        claim: _firstOpen,
        clips: {fullHd: master, compatible: cut},
        order: const [fullHd, compatible],
        opened: opened,
      );
      expect(opened, [fullHd, compatible]);
      expect(master.released, isTrue);
      expect(master.starts, 0);
      expect(cut.starts, 1);
      expect(find.byKey(_film), findsOneWidget);
      expect(find.text('Existing welcome'), findsNothing);

      cut.value = cut.value.copyWith(
        position: const Duration(seconds: 8),
        isCompleted: true,
      );
      await tester.pumpAndSettle();
      expect(cut.released, isTrue);
      expect(find.text('Existing welcome'), findsOneWidget);
    });

    testWidgets('a decoder error while playing continues on the 720p cut', (
      tester,
    ) async {
      final master = _Clip(asset: fullHd);
      final cut = _Clip(asset: compatible);
      await _mount(
        tester,
        master,
        claim: _firstOpen,
        clips: {fullHd: master, compatible: cut},
        order: const [fullHd, compatible],
      );
      expect(master.starts, 1);
      await tester.tap(find.byTooltip('Mute intro'));
      await tester.pump();

      master.value = const VideoPlayerValue.erroneous('decoder error');
      await tester.pumpAndSettle();
      expect(master.released, isTrue);
      expect(cut.starts, 1);
      // The muted choice carries over to the replacement player.
      expect(cut.volumeChanges, [0]);
      expect(find.text('Existing welcome'), findsNothing);
      expect(find.byKey(_film), findsOneWidget);
    });

    testWidgets('a stalled Full HD clip continues on the 720p cut', (
      tester,
    ) async {
      final master = _Clip(asset: fullHd);
      final cut = _Clip(asset: compatible);
      await _mount(
        tester,
        master,
        claim: _firstOpen,
        clips: {fullHd: master, compatible: cut},
        order: const [fullHd, compatible],
      );
      // The decoder accepted the stream but the position never moves.
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(master.released, isTrue);
      expect(cut.starts, 1);
      expect(find.text('Existing welcome'), findsNothing);
    });

    testWidgets('a stall just before the end hands off to welcome', (
      tester,
    ) async {
      final clip = _Clip();
      await _mount(tester, clip, claim: _firstOpen);
      clip.value = clip.value.copyWith(
        position: const Duration(milliseconds: 7661),
      );
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('Existing welcome'), findsOneWidget);
      expect(clip.released, isTrue);
    });

    testWidgets('Android without a Full HD decoder opens only the 720p cut', (
      tester,
    ) async {
      final cut = _Clip(asset: compatible);
      final opened = <String>[];
      await _mount(
        tester,
        cut,
        claim: _firstOpen,
        clips: {compatible: cut},
        order: const [compatible],
        opened: opened,
      );
      expect(opened, [compatible]);
      expect(cut.starts, 1);
    });

    testWidgets('when every asset fails the guest lands on welcome', (
      tester,
    ) async {
      final master = _Clip(asset: fullHd, failToOpen: true);
      final cut = _Clip(asset: compatible, failToOpen: true);
      await _mount(
        tester,
        master,
        claim: _firstOpen,
        clips: {fullHd: master, compatible: cut},
        order: const [fullHd, compatible],
      );
      expect(master.released, isTrue);
      expect(cut.released, isTrue);
      expect(find.byKey(_film), findsNothing);
      expect(find.text('Existing welcome'), findsOneWidget);
    });
  });

  group('session navigation', () {
    Future<void> mountSession(
      WidgetTester tester,
      SessionStore store, {
      required Future<bool> Function() claim,
      required _Clip clip,
      required void Function() onIntro,
    }) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        themed(
          SessionGate(
            api: fakeApi(),
            sessionStore: store,
            introBuilder: (welcome) {
              onIntro();
              return ApexIntroGate(
                welcome: welcome,
                claimFirstOpen: claim,
                createController: (_) => clip,
                playbackOrder: () async => const [
                  ApexIntroController.fullHdAsset,
                ],
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets(
      'first-time guest: launch appears on the first completion frame',
      (tester) async {
        final clip = _Clip();
        var intros = 0;
        await mountSession(
          tester,
          SessionStore(memoryOnly: true),
          claim: _firstOpen,
          clip: clip,
          onIntro: () => intros++,
        );
        expect(intros, greaterThan(0));
        expect(clip.starts, 1);
        expect(find.byKey(_film), findsOneWidget);

        clip.value = clip.value.copyWith(
          position: const Duration(milliseconds: 7999),
        );
        await tester.pump();
        expect(find.byType(LaunchScreen), findsNothing);

        clip.value = clip.value.copyWith(
          position: const Duration(seconds: 8),
          isCompleted: true,
        );
        await tester.pump();
        expect(find.byType(LaunchScreen), findsOneWidget);
        expect(find.byType(SignInScreen, skipOffstage: false), findsNothing);
        expect(clip.released, isTrue);

        await tester.pump(const Duration(seconds: 3));
        expect(find.byType(LaunchScreen), findsOneWidget);
        expect(find.byType(SignInScreen, skipOffstage: false), findsNothing);

        await tester.tap(find.text('Get Started'));
        await tester.pumpAndSettle();
        expect(find.byType(SignInScreen), findsOneWidget);
        expect(find.text('Welcome back'), findsOneWidget);

        await tester.tap(find.text('Sign Up'));
        await tester.pumpAndSettle();
        expect(find.text('Create Account'), findsOneWidget);
      },
    );

    testWidgets('returning guest: the usual launch screen, no film', (
      tester,
    ) async {
      final clip = _Clip();
      await mountSession(
        tester,
        SessionStore(memoryOnly: true),
        claim: () async => false,
        clip: clip,
        onIntro: () {},
      );
      expect(find.byType(LaunchScreen), findsOneWidget);
      expect(find.text('Get Started'), findsOneWidget);
      expect(find.byKey(_film), findsNothing);
      expect(clip.starts, 0);
      await clip.dispose();
    });

    testWidgets('signed-in user: straight to Home, the intro never builds', (
      tester,
    ) async {
      final store = SessionStore(memoryOnly: true);
      await store.saveToken('signed-in-token');
      final clip = _Clip();
      var intros = 0;
      await mountSession(
        tester,
        store,
        claim: _firstOpen,
        clip: clip,
        onIntro: () => intros++,
      );
      expect(intros, 0);
      expect(find.byKey(const ValueKey('home-wordmark')), findsOneWidget);
      expect(find.byKey(_film), findsNothing);
      expect(clip.starts, 0);
      await clip.dispose();
    });
  });
}
