// Apex's island: the 3D hero of the ClicksOne home screen. Version 2.
//
// The whole island is ONE file inside the app: assets/apex/apex_home.html.
// No server, no internet and no other web files are needed.
//
// Talking to Apex:
//   controller.openAI()      search tapped: Apex turns to the user, icon halo appears
//   controller.thinking()    question sent to your AI service (later release)
//   controller.answer()      answer arrived: Apex presents it
//   controller.closeAI()     sheet closed: Apex goes back to his day
//   controller.preview('07:00') / preview(null)   jump to a time / back to the live clock (testing only)
//
// Apex tells the app what he is doing through onActivity, for example
//   {"type":"activity","activity":"breakfast_loop","label":"Having lunch","station":"patio","time":"13:05"}

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// The one island file. Do not split it and do not load it from a web address.
const String kApexSceneAsset = 'assets/apex/apex_home.html';

/// The build this Dart file belongs to. The island reports its own build when it is ready,
/// so an old island file left in the project is noticed at once in debug mode.
const String kApexBuild = '2.0.2';

class ApexSceneController {
  WebViewController? _web;
  void _attach(WebViewController c) => _web = c;

  Future<void> _call(String js) async {
    final w = _web;
    if (w != null) await w.runJavaScript('window.Apex && $js');
  }

  Future<void> openAI() => _call('Apex.openAI()');
  Future<void> thinking() => _call('Apex.thinking()');
  Future<void> answer() => _call('Apex.answer()');
  Future<void> closeAI() => _call('Apex.closeAI()');
  Future<void> preview(String? hhmm) =>
      _call(hhmm == null ? 'Apex.preview(null)' : 'Apex.preview(${jsonEncode(hhmm)})');

  /// Replace Apex's daily schedule at runtime (rows of time, activity, after, label).
  Future<void> setSchedule(List<Map<String, dynamic>> rows) =>
      _call('Apex.setSchedule(${jsonEncode(rows)})');
}

class ApexScene extends StatefulWidget {
  const ApexScene({
    super.key,
    required this.controller,
    this.onActivity,
    this.onReady,
    this.onFailed,
  });

  final ApexSceneController controller;
  final void Function(Map<String, dynamic> activity)? onActivity;

  /// The island is drawn and moving. Hide the ClicksOne loading screen now.
  final VoidCallback? onReady;

  /// The island could not start. Hide the loading screen too, so the app stays usable.
  final VoidCallback? onFailed;

  @override
  State<ApexScene> createState() => _ApexSceneState();
}

class _ApexSceneState extends State<ApexScene> with WidgetsBindingObserver {
  late final WebViewController _web;
  bool _failed = false;

  // ---- ClicksOne app addition: pause the island while it cannot be seen ----
  // The island keeps drawing 60 times a second even on another tab, which
  // makes phones lag. This holds its frames while Home is hidden (another
  // tab or screen on top, both turn TickerMode off) or the app is in the
  // background, and lets them run again on return. The island file itself
  // is not changed: a small script is added once the page has loaded.
  static const _gateScript = '''
(function () {
  if (window.__apexGate) return;
  var raf = window.requestAnimationFrame.bind(window), paused = false, held = [];
  window.requestAnimationFrame = function (cb) {
    if (paused) { held.push(cb); return 0; }
    return raf(cb);
  };
  window.__apexGate = {
    pause: function () { paused = true; },
    resume: function () {
      if (!paused) return;
      paused = false;
      var run = held; held = [];
      run.forEach(function (cb) { raf(cb); });
    }
  };
})();''';
  bool _loaded = false;
  bool _visible = true;
  bool _foreground = true;
  bool? _sentRunning;

  void _syncRunning({bool force = false}) {
    if (!_loaded) return;
    final running = _visible && _foreground;
    if (!force && running == _sentRunning) return;
    _sentRunning = running;
    _web
        .runJavaScript(
          'window.__apexGate && window.__apexGate.'
          '${running ? 'resume' : 'pause'}()',
        )
        .catchError((Object _) {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = TickerMode.valuesOf(context).enabled;
    _syncRunning();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _syncRunning();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
  // ---- end of the ClicksOne app addition ----

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..enableZoom(false) // the island has its own pinch zoom; the page itself must not zoom
      ..setBackgroundColor(const Color(0xFF1F1447))
      // The channel must be added before the page is loaded: it also tells the page it is inside the app.
      ..addJavaScriptChannel('ApexChannel', onMessageReceived: _onMessage)
      ..setNavigationDelegate(NavigationDelegate(
        onPageFinished: (_) async {
          // ClicksOne app addition: see _gateScript.
          try {
            await _web.runJavaScript(_gateScript);
            _loaded = true;
            _syncRunning(force: true);
          } catch (_) {}
        },
        onWebResourceError: (e) {
          if (e.isForMainFrame ?? true) _fail();
        },
      ))
      ..loadFlutterAsset(kApexSceneAsset);
    widget.controller._attach(_web);
  }

  void _onMessage(JavaScriptMessage m) {
    if (!mounted) return;
    Map<String, dynamic> msg;
    try {
      msg = jsonDecode(m.message) as Map<String, dynamic>;
    } catch (_) {
      return;
    }
    switch (msg['type']) {
      case 'ready':
        assert(msg['build'] == kApexBuild,
            'Old island file in the app: found ${msg['build']}, expected $kApexBuild. Replace $kApexSceneAsset.');
        widget.onReady?.call();
        break;
      case 'activity':
        widget.onActivity?.call(msg);
        break;
      case 'error':
        debugPrint('Apex island: ${msg['message']}');
        _fail();
        break;
    }
  }

  void _fail() {
    if (!mounted || _failed) return;
    setState(() => _failed = true);
    widget.onFailed?.call();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        WebViewWidget(
          controller: _web,
          // give the island every touch, so a pinch or drag is never taken by a scrolling parent
          gestureRecognizers: {Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer())},
        ),
        if (_failed)
          ColoredBox(
            color: const Color(0xFF1F1447),
            child: Center(
              child: TextButton(
                onPressed: () {
                  setState(() => _failed = false);
                  _loaded = false;
                  _web.loadFlutterAsset(kApexSceneAsset);
                },
                child: const Text("Apex's island could not start. Tap to try again.",
                    textAlign: TextAlign.center, style: TextStyle(color: Color(0xFFEFEAFC))),
              ),
            ),
          ),
      ],
    );
  }
}
