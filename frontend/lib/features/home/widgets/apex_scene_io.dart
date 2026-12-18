import 'dart:async';
import 'dart:convert';
import 'dart:io';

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

  @override
  State<ApexScene> createState() => _ApexSceneState();
}

class _ApexSceneState extends State<ApexScene> with WidgetsBindingObserver {
  HttpServer? _server;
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
      if (!mounted) {
        await server.close(force: true);
        return;
      }
      _server = server;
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
        Uri.parse('http://127.0.0.1:${server.port}/index.html?embed=1'),
      );
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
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
    await _server?.close(force: true);
    _server = null;
    if (mounted) await _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller._detach();
    unawaited(_server?.close(force: true) ?? Future<void>.value());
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
        if (!_ready && !_failed) const IgnorePointer(child: _ApexLoading()),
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

class _ApexLoading extends StatelessWidget {
  const _ApexLoading();

  @override
  Widget build(BuildContext context) => const ColoredBox(
    color: Color(0xFF120C20),
    child: Center(
      child: Text(
        "Building Apex's base...",
        style: TextStyle(color: Color(0xFFCFC7EA)),
      ),
    ),
  );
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

class _ApexAssetServer {
  static Future<HttpServer> start() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    unawaited(_serve(server));
    return server;
  }

  static Future<void> _serve(HttpServer server) async {
    await for (final request in server) {
      final path = request.uri.path == '/'
          ? 'index.html'
          : request.uri.path.substring(1);
      if (path.contains('..') || path.isEmpty) {
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
        continue;
      }
      try {
        final data = await rootBundle.load('assets/apex_home/$path');
        request.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = _contentType(path)
          ..headers.set('Cache-Control', 'no-store')
          ..add(
            data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          );
      } catch (_) {
        request.response.statusCode = HttpStatus.notFound;
      }
      await request.response.close();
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
