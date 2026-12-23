// ClicksOne home screen, matching the approved design. Version 2.
// Violet header with logo and greeting, Apex's island, search bar under it, all 14 specialists,
// white tab bar. The ClicksOne loading screen covers everything until the island is ready.
// Release 1 has no AI service: askBackend() returns a fixed sample answer.

import 'dart:async';

import 'package:flutter/material.dart';

import 'apex_scene.dart';
import 'clicksone_loading.dart';

const _violet = Color(0xFF60449B);
const _lavender = Color(0xFFF5F3FF);
const _ink = Color(0xFF1C1828);
const _muted = Color(0xFF7B7592);

class Specialist {
  const Specialist(this.name, this.service, this.asset, this.color);
  final String name, service, asset;
  final Color color;
}

const specialists = <Specialist>[
  Specialist('Icon', 'Branding', 'assets/specialists/av-branding.jpg', Color(0xFFF97316)),
  Specialist('Nexa', 'UI/UX', 'assets/specialists/av-uiux.jpg', Color(0xFF8B5CF6)),
  Specialist('Aksel', 'Web', 'assets/specialists/av-web.jpg', Color(0xFF14B8A6)),
  Specialist('Lyra', 'Decks', 'assets/specialists/av-presentation.jpg', Color(0xFFDB2777)),
  Specialist('Victor', 'Print', 'assets/specialists/av-print.jpg', Color(0xFF7C3AED)),
  Specialist('Ziva', 'Motion', 'assets/specialists/av-motion.jpg', Color(0xFFA855F7)),
  Specialist('Jinpark', 'Video', 'assets/specialists/av-video.jpg', Color(0xFFE11D48)),
  Specialist('Nero', 'Graphics', 'assets/specialists/av-graphic.jpg', Color(0xFF6D28D9)),
  Specialist('Blaze', 'Illustration', 'assets/specialists/av-illustration.jpg', Color(0xFF3B82F6)),
  Specialist('Knox', 'Social', 'assets/specialists/av-social.jpg', Color(0xFFFB923C)),
  Specialist('Nova', 'Advertising', 'assets/specialists/av-advertising.jpg', Color(0xFFF59E0B)),
  Specialist('Zora', 'Ecommerce', 'assets/specialists/av-ecommerce.jpg', Color(0xFF22C55E)),
  Specialist('Jacks', 'Email', 'assets/specialists/av-email.jpg', Color(0xFF2563EB)),
  Specialist('Goldie', 'Fashion', 'assets/specialists/av-fashion.jpg', Color(0xFFEAB308)),
];

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final apex = ApexSceneController();
  int _tab = 0;
  bool _loading = true;
  Timer? _latest;

  @override
  void initState() {
    super.initState();
    // Never keep anyone waiting longer than this, whatever happens to the island.
    _latest = Timer(const Duration(seconds: 12), _showApp);
  }

  @override
  void dispose() {
    _latest?.cancel();
    super.dispose();
  }

  void _showApp() {
    _latest?.cancel();
    if (mounted && _loading) setState(() => _loading = false);
  }

  String get _greeting {
    final h = DateTime.now().hour;
    if (h >= 5 && h < 11) return 'Good morning ☀';
    if (h >= 11 && h < 16) return 'Good afternoon 🌤';
    if (h >= 16 && h < 20) return 'Good evening 🌆';
    return 'Good night 🌙';
  }

  Future<String> askBackend(String question) async {
    // Later release: call your AI service here and return its answer text.
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    return 'Nero is your specialist for "$question". Pick Basic, Standard or Premium on the profile.';
  }

  Future<void> _openAssistant() async {
    await apex.openAI();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      barrierColor: Colors.black38,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _AssistantSheet(apex: apex, ask: askBackend),
    );
    await apex.closeAI();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      _home(context),
      Positioned.fill(child: ClicksOneLoading(visible: _loading)),
    ]);
  }

  Widget _home(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(children: [
        // header
        Container(
          width: double.infinity,
          padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 16, 20, 16),
          decoration: const BoxDecoration(
            gradient: RadialGradient(center: Alignment(0.45, -0.6), radius: 1.6,
                colors: [Color(0xFF60449B), Color(0xFF3A2870), Color(0xFF1A1236)]),
          ),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_greeting, style: const TextStyle(color: Color(0xFFD8D1F7), fontSize: 13)),
                const SizedBox(height: 4),
                Image.asset('assets/brand/logo-full.png', height: 34),
              ]),
            ),
            Stack(clipBehavior: Clip.none, children: [
              const CircleAvatar(radius: 19, backgroundColor: Color(0x1AFFFFFF),
                  child: Icon(Icons.notifications_none, color: Colors.white, size: 20)),
              Positioned(right: -3, top: -2, child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(color: const Color(0xFFFF5A4E), borderRadius: BorderRadius.circular(10)),
                child: const Text('3', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
              )),
            ]),
          ]),
        ),
        // Apex's island
        Expanded(child: ApexScene(controller: apex, onReady: _showApp, onFailed: _showApp)),
        // search + specialists
        Container(
          color: _lavender,
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            GestureDetector(
              onTap: _openAssistant,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2DCF3))),
                child: const Row(children: [
                  Icon(Icons.search, size: 18, color: _muted), SizedBox(width: 10),
                  Text('Search services…', style: TextStyle(color: _muted, fontSize: 14)),
                ]),
              ),
            ),
            const SizedBox(height: 14),
            const Text('Specialists', style: TextStyle(color: _ink, fontSize: 14, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            GridView.count(
              crossAxisCount: 7, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8, childAspectRatio: 0.62,
              children: [for (final s in specialists) _Avatar(s)],
            ),
          ]),
        ),
      ]),
      bottomNavigationBar: NavigationBar(
        backgroundColor: Colors.white, indicatorColor: const Color(0x1460449B),
        selectedIndex: _tab, onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home, color: _violet), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.search), label: 'Services'),
          NavigationDestination(icon: Icon(Icons.chat_bubble_outline), label: 'Messages'),
          NavigationDestination(icon: Icon(Icons.person_outline), label: 'Profile'),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar(this.s);
  final Specialist s;
  @override
  Widget build(BuildContext context) => Column(children: [
        Container(
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: s.color, width: 2)),
          child: CircleAvatar(radius: 19, backgroundImage: AssetImage(s.asset)),
        ),
        const SizedBox(height: 3),
        Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: _ink, fontSize: 10.5, fontWeight: FontWeight.w600)),
        Text(s.service, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _muted, fontSize: 9)),
      ]);
}

class _AssistantSheet extends StatefulWidget {
  const _AssistantSheet({required this.apex, required this.ask});
  final ApexSceneController apex;
  final Future<String> Function(String) ask;
  @override
  State<_AssistantSheet> createState() => _AssistantSheetState();
}

class _AssistantSheetState extends State<_AssistantSheet> {
  final _q = TextEditingController();
  String _answer = "All yours. Tell me what you need and I'll match you with the right specialist.";
  bool _busy = false;

  Future<void> _send() async {
    final text = _q.text.trim();
    if (text.isEmpty || _busy) return;
    setState(() { _busy = true; _answer = 'Apex is thinking…'; });
    await widget.apex.thinking();
    final a = await widget.ask(text);
    await widget.apex.answer();
    if (mounted) setState(() { _busy = false; _answer = a; _q.clear(); });
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(16, 14, 16, MediaQuery.of(context).viewInsets.bottom + 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Apex', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: _ink)),
          const SizedBox(height: 10),
          Container(
            width: double.infinity, padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: _lavender, borderRadius: BorderRadius.circular(12)),
            child: Text(_answer, style: const TextStyle(fontSize: 14, color: _ink)),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: TextField(controller: _q, onSubmitted: (_) => _send(),
                decoration: const InputDecoration(hintText: 'Describe your project', border: OutlineInputBorder()))),
            const SizedBox(width: 8),
            FilledButton(onPressed: _busy ? null : _send, style: FilledButton.styleFrom(backgroundColor: _violet), child: const Text('Ask')),
          ]),
        ]),
      );
}
