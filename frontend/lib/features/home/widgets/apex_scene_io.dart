import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';

class ApexSceneController {
  WebViewController? _web;
  bool _ready = false;
  String? _assistantAction;

  void _attach(WebViewController web) {
    _web = web;
    _ready = false;
  }

  void _detach() {
    _web = null;
    _ready = false;
  }

  void _markReady() {
    _ready = true;
    final action = _assistantAction;
    if (action == null) return;
    unawaited(
      _call(
        action == 'openAI' ? 'Apex.openAI()' : 'Apex.openAI(); Apex.$action()',
      ),
    );
  }

  Future<void> _call(String javascript) async {
    final web = _web;
    if (!_ready || web == null) return;
    try {
      await web.runJavaScript('if (window.Apex) { $javascript }');
    } on PlatformException catch (error) {
      debugPrint('Apex scene bridge: ${error.code}');
    }
  }

  Future<void> _showAssistant(String action) {
    if (_assistantAction == null && action != 'openAI') return Future.value();
    _assistantAction = action;
    return _call('Apex.$action()');
  }

  Future<void> openAI() => _showAssistant('openAI');
  Future<void> thinking() => _showAssistant('thinking');
  Future<void> answer() => _showAssistant('answer');

  Future<void> closeAI() {
    _assistantAction = null;
    return _call('Apex.closeAI()');
  }

  Future<void> zoomIn() => _call('Apex.zoomIn()');

  Future<void> zoomOut() => _call('Apex.zoomOut()');

  Future<void> preview(String? hhmm) =>
      _call('Apex.preview(${jsonEncode(hhmm)})');

  Future<void> setSchedule(List<Map<String, dynamic>> rows) =>
      _call('Apex.setSchedule(${jsonEncode(rows)})');
}

class ApexScene extends StatefulWidget {
  const ApexScene({
    super.key,
    required this.controller,
    this.onActivity,
    this.onReady,
  });

  final ApexSceneController controller;
  final void Function(Map<String, dynamic> activity)? onActivity;
  final VoidCallback? onReady;

  /// Call once when the app starts: gets the scene's server and its big
  /// files ready in the background, so the island shows quickly on Home.
  static void warmUp() {
    if (Platform.isAndroid || Platform.isIOS) _ApexAssetServer.warmUp();
  }

  @override
  State<ApexScene> createState() => _ApexSceneState();
}

class _ApexSceneState extends State<ApexScene> with WidgetsBindingObserver {
  WebViewController? _web;
  bool _ready = false;
  bool _failed = false;
  bool _supported = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // `Platform.isAndroid` keeps the host-side widget suite from opening a
    // real socket while still enabling the WebView on Android/iOS releases.
    _supported = Platform.isAndroid || Platform.isIOS;
    if (_supported) {
      unawaited(_start());
    }
  }

  Future<void> _start() async {
    try {
      final server = await _ApexAssetServer.start();
      if (!mounted) return;
      final web = WebViewController();
      await web.setJavaScriptMode(JavaScriptMode.unrestricted);
      await web.setBackgroundColor(const Color(0xFF120C20));
      await web.addJavaScriptChannel(
        'ApexChannel',
        onMessageReceived: (message) {
          if (!mounted || !identical(_web, web)) return;
          Map<String, dynamic> data;
          try {
            data = jsonDecode(message.message) as Map<String, dynamic>;
          } catch (_) {
            return;
          }
          if (data['type'] == 'ready') {
            widget.controller._markReady();
            setState(() => _ready = true);
            // Opened while hidden (another tab): stay paused.
            _sendRunning(force: true);
            widget.onReady?.call();
          } else if (data['type'] == 'activity') {
            widget.onActivity?.call(data);
          } else if (data['type'] == 'error') {
            setState(() => _failed = true);
          }
        },
      );
      await web.setNavigationDelegate(
        NavigationDelegate(
          onWebResourceError: (error) {
            if (mounted &&
                identical(_web, web) &&
                (error.isForMainFrame ?? true)) {
              setState(() => _failed = true);
            }
          },
        ),
      );
      if (!mounted) return;
      widget.controller._attach(web);
      setState(() => _web = web);
      await web.loadRequest(
        Uri.parse(
          'http://127.0.0.1:${server.port}/index.html?embed=1'
          // Android phones vary a lot: a lighter scene keeps the app smooth.
          '${Platform.isAndroid ? '&lite=1' : ''}',
        ),
      );
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  /// Whether Home (and so this scene) can be seen: false on another tab,
  /// under another screen (both turn tickers off) or with the app away.
  bool _visible = true;
  bool _foreground = true;
  bool? _sent;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = TickerMode.valuesOf(context).enabled;
    _sendRunning();
  }

  /// Draws the 3D scene only while it is on screen; hidden, it draws no
  /// frames, so the phone's GPU is free for the screen in front.
  void _sendRunning({bool force = false}) {
    final web = _web;
    final running = _visible && _foreground;
    if (web == null || !_ready || (!force && _sent == running)) return;
    _sent = running;
    unawaited(
      web
          .runJavaScript(
            "window.Apex && Apex.${running ? 'resume' : 'pause'} && "
            "Apex.${running ? 'resume' : 'pause'}()",
          )
          .catchError((Object _) {}),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _sendRunning();
    final web = _web;
    if (web == null) return;
    // Android WebView suspends its compositor when the host Activity is
    // backgrounded. These events also let the supplied scene recover its
    // clock and animation when the Activity returns.
    final event = state == AppLifecycleState.resumed ? 'focus' : 'blur';
    unawaited(web.runJavaScript("window.dispatchEvent(new Event('$event'))"));
  }

  Future<void> _retry() async {
    widget.controller._detach();
    setState(() {
      _failed = false;
      _ready = false;
      _web = null;
    });
    if (mounted) await _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller._detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_supported) {
      return const _ApexUnavailable();
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        if (_web != null)
          WebViewWidget(
            controller: _web!,
            gestureRecognizers: {
              Factory<TapGestureRecognizer>(TapGestureRecognizer.new),
              Factory<HorizontalDragGestureRecognizer>(
                HorizontalDragGestureRecognizer.new,
              ),
            },
          ),
        // Shows at once, then fades into the live 3D island when it is ready.
        IgnorePointer(
          ignoring: _ready || _failed,
          child: AnimatedOpacity(
            opacity: _ready || _failed ? 0 : 1,
            duration: const Duration(milliseconds: 650),
            curve: Curves.easeOut,
            child: const _ApexLoading(),
          ),
        ),
        if (_failed)
          ColoredBox(
            color: const Color(0xFF120C20),
            child: Center(
              child: TextButton(
                onPressed: _retry,
                child: const Text('Apex could not load. Tap to retry.'),
              ),
            ),
          ),
      ],
    );
  }
}

/// A soft, blurred picture of the island (sea, beach, grass) with a gently
/// pulsing label, shown the moment Home opens while the real scene loads.
class _ApexLoading extends StatefulWidget {
  const _ApexLoading();

  @override
  State<_ApexLoading> createState() => _ApexLoadingState();
}

class _ApexLoadingState extends State<_ApexLoading>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: const CustomPaint(painter: _IslandPainter()),
      ),
      Align(
        alignment: const Alignment(0, 0.82),
        child: FadeTransition(
          opacity: Tween(begin: 0.55, end: 1.0).animate(_pulse),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xFF120C20).withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text(
              "Building Apex's base...",
              style: TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
        ),
      ),
    ],
  );
}

class _IslandPainter extends CustomPainter {
  const _IslandPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFF39B8D8), Color(0xFF1C86B0), Color(0xFF0F5F86)],
          stops: [0, 0.6, 1],
        ).createShader(rect),
    );
    final center = size.center(Offset(-size.width * 0.04, 0));
    final island = Rect.fromCenter(
      center: center,
      width: size.width * 0.92,
      height: size.height * 0.82,
    );
    canvas
      ..drawOval(island, Paint()..color = const Color(0xFFEBD9AE))
      ..drawOval(
        island.deflate(size.shortestSide * 0.06),
        Paint()..color = const Color(0xFF4E8F3A),
      )
      ..drawOval(
        Rect.fromCenter(
          center: center.translate(-size.width * 0.1, -size.height * 0.08),
          width: size.width * 0.28,
          height: size.height * 0.26,
        ),
        Paint()..color = const Color(0xFFD8D2CC),
      )
      ..drawOval(
        Rect.fromCenter(
          center: center.translate(size.width * 0.16, -size.height * 0.12),
          width: size.width * 0.22,
          height: size.height * 0.2,
        ),
        Paint()..color = const Color(0xFFF2EEE8),
      );
  }

  @override
  bool shouldRepaint(_IslandPainter oldDelegate) => false;
}

class _ApexUnavailable extends StatelessWidget {
  const _ApexUnavailable();

  @override
  Widget build(BuildContext context) => const ColoredBox(
    color: Color(0xFF120C20),
    child: Center(
      child: Text(
        'Apex island is available in the offline Android build.',
        textAlign: TextAlign.center,
        style: TextStyle(color: Color(0xFFCFC7EA)),
      ),
    ),
  );
}

/// Serves the bundled scene to the WebView over loopback. One server for the
/// whole app, started early by [ApexScene.warmUp]; files are read from the
/// bundle once and kept in memory, and requests are answered side by side,
/// so the scene's parallel downloads (two 5 MB models, textures, scripts)
/// are not queued one after another.
class _ApexAssetServer {
  static Future<HttpServer>? _shared;
  static final _cache = <String, Future<Uint8List>>{};

  /// The biggest files, read into memory before Home opens.
  static const _heavy = [
    'index.html',
    'leader-glb.txt',
    'apex-glb.txt',
    'leader_manifest.json',
    'schedule.json',
    'vendor/three.min.js',
    'vendor/GLTFLoader.js',
    'vendor/RoomEnvironment.js',
    'vendor/Sky.js',
    'vendor/Water.js',
    'tex-grass.jpg',
    'tex-waternormals.jpg',
    'tex-wood.jpg',
    'tex-wood-rough.jpg',
    'tex-brick.jpg',
  ];

  static Future<HttpServer> start() => _shared ??= _bind();

  static void warmUp() {
    unawaited(start().then<void>((_) {}, onError: (_) {}));
    for (final path in _heavy) {
      unawaited(_bytes(path).then<void>((_) {}, onError: (_) {}));
    }
  }

  static Future<HttpServer> _bind() async {
    final HttpServer server;
    try {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    } catch (_) {
      _shared = null;
      rethrow;
    }
    server.listen((request) => unawaited(_serve(request)));
    return server;
  }

  static Future<Uint8List> _bytes(String path) {
    final cached = _cache[path];
    if (cached != null) return cached;
    final loading = rootBundle
        .load('assets/apex_home/$path')
        .then(
          (data) =>
              data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        );
    _cache[path] = loading;
    // A file that is not there is not remembered, so a retry tries again.
    loading.catchError((Object _) {
      _cache.remove(path);
      return Uint8List(0);
    });
    return loading;
  }

  static Future<void> _serve(HttpRequest request) async {
    final path = request.uri.path == '/'
        ? 'index.html'
        : request.uri.path.substring(1);
    try {
      if (path.contains('..') || path.isEmpty) {
        request.response.statusCode = HttpStatus.notFound;
      } else {
        final bytes = await _bytes(path);
        request.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = _contentType(path)
          ..headers.set('Cache-Control', 'max-age=86400')
          ..add(bytes);
      }
    } catch (_) {
      request.response.statusCode = HttpStatus.notFound;
    }
    try {
      await request.response.close();
    } catch (_) {
      // The WebView went away mid-request.
    }
  }

  static ContentType _contentType(String path) {
    final extension = path.split('.').last.toLowerCase();
    return switch (extension) {
      'html' => ContentType.html,
      'js' => ContentType('application', 'javascript', charset: 'utf-8'),
      'json' => ContentType.json,
      'jpg' || 'jpeg' => ContentType('image', 'jpeg'),
      'png' => ContentType('image', 'png'),
      'txt' => ContentType.text,
      _ => ContentType.binary,
    };
  }
}
