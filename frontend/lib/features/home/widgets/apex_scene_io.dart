import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';

class ApexSceneController {
  WebViewController? _web;

  void _attach(WebViewController web) => _web = web;

  Future<void> _call(String javascript) async {
    final web = _web;
    if (web != null) {
      await web.runJavaScript('window.Apex && $javascript');
    }
  }

  Future<void> openAI() => _call('Apex.openAI()');
  Future<void> thinking() => _call('Apex.thinking()');
  Future<void> answer() => _call('Apex.answer()');
  Future<void> closeAI() => _call('Apex.closeAI()');

  Future<void> preview(String? hhmm) => _call(
    hhmm == null ? 'Apex.preview(null)' : 'Apex.preview(${jsonEncode(hhmm)})',
  );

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
      final web = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(const Color(0xFF8FC3E6))
        ..addJavaScriptChannel(
          'ApexChannel',
          onMessageReceived: (message) {
            Map<String, dynamic> data;
            try {
              data = jsonDecode(message.message) as Map<String, dynamic>;
            } catch (_) {
              return;
            }
            if (data['type'] == 'ready') {
              if (mounted) setState(() => _ready = true);
              widget.onReady?.call();
            } else if (data['type'] == 'activity') {
              widget.onActivity?.call(data);
            }
          },
        )
        ..setNavigationDelegate(
          NavigationDelegate(
            onWebResourceError: (error) {
              if (error.isForMainFrame ?? true) {
                if (mounted) setState(() => _failed = true);
              }
            },
          ),
        );
      _server = server;
      _web = web;
      widget.controller._attach(web);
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
    if (mounted) {
      setState(() {
        _failed = false;
        _ready = false;
      });
    }
    await _server?.close(force: true);
    _server = null;
    _web = null;
    await _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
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
        if (_web != null) WebViewWidget(controller: _web!),
        if (_web == null && !_failed) const _ApexLoading(),
        if (!_ready && _web != null && !_failed) const _ApexLoading(),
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
