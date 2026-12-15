import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../messages/data/messages_repository.dart';
import '../../messages/widgets/notification_bell.dart';
import '../../profile/data/profile_repository.dart';
import '../../profile/models/profile_service.dart';
import '../../profile/screens/profile_screen.dart' show ProfileServiceRow;
import '../services/assistant_service.dart';
import '../widgets/apex_scene.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    this.profileRepository,
    this.messagesRepository,
    this.now,
    super.key,
  });

  final ProfileRepository? profileRepository;

  /// Lets the bell's message notifications open the live Clicks Team chat.
  final MessagesRepository? messagesRepository;

  /// Clock for the greeting; tests pass a fixed time.
  final DateTime Function()? now;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _searchController = TextEditingController();
  final _apex = ApexSceneController();
  final AssistantService _assistant = const LocalAssistantService();
  String _query = '';
  List<ProfileService> _services = const [];
  String? _firstName;
  bool _live = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final profileFuture = widget.profileRepository?.fetch();
      final profile = profileFuture == null ? null : await profileFuture;
      if (mounted) {
        setState(() {
          _services = profile?.services ?? demoProfileServices;
          _live = profile != null;
          final name = profile?.name.trim() ?? '';
          _firstName = name.isEmpty ? null : name.split(RegExp(r'\s+')).first;
          _error = null;
        });
      }
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error.toString());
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

  void _clearSearch() {
    _searchController.clear();
    setState(() => _query = '');
  }

  Future<void> _openAssistant() async {
    await _apex.openAI();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colors.surface,
      barrierColor: Colors.black38,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _AssistantSheet(apex: _apex, service: _assistant),
    );
    await _apex.closeAI();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final query = _query.trim().toLowerCase();
    final services = _services
        .where((service) => service.name.toLowerCase().contains(query))
        .toList();
    // White status bar icons on the dark header, in both modes.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: colors.background,
        body: CustomScrollView(
          // Keep the compact demo service list built for accessibility and
          // for the existing Home widget contract; the page remains scrollable.
          cacheExtent: 10000,
          slivers: [
            SliverToBoxAdapter(
              child: _HomeHeader(
                greeting: _greeting,
                messagesRepository: widget.messagesRepository,
                search: _HeaderSearchField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _query = value),
                  onClear: _clearSearch,
                  onTap: _openAssistant,
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(height: 280, child: ApexScene(controller: _apex)),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          _error!,
                          style: TextStyle(color: colors.danger, fontSize: 12),
                        ),
                      ),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Explore services',
                            style: TextStyle(
                              color: colors.text,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        _Pill(
                          label: '${services.length} available',
                          color: colors.accentText,
                          background: colors.primarySoft,
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Specialists',
                      style: TextStyle(
                        color: colors.text,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 102,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: homeSpecialists.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 12),
                        itemBuilder: (context, index) => _SpecialistAvatar(
                          specialist: homeSpecialists[index],
                        ),
                      ),
                    ),
                    if (!_live && _services.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'DEMO DATA - sample services until you sign in.',
                        style: TextStyle(
                          color: colors.mutedText,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    if (_live && _services.isEmpty)
                      const _EmptyState(
                        icon: AppIcons.servicesOutline,
                        title: 'No services yet',
                        message:
                            'Open the Services tab to explore what Clicksone offers.',
                      )
                    else if (services.isEmpty && _services.isNotEmpty)
                      _EmptyState(
                        title: 'No services match "${_query.trim()}".',
                        message:
                            'Try another name, or open the Services tab to browse all.',
                      )
                    else
                      for (final service in services) ...[
                        ProfileServiceRow(service: service),
                        const SizedBox(height: 12),
                      ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dark navy header with a violet glow: greeting, "Clicks Studio", the
/// notification bell and the service search.
class _HomeHeader extends StatelessWidget {
  const _HomeHeader({
    required this.greeting,
    required this.search,
    this.messagesRepository,
  });

  final String greeting;
  final Widget search;
  final MessagesRepository? messagesRepository;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(30)),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF0B0918),
              Color(0xFF17102F),
              Color(0xFF2F187A),
              Color(0xFF5426E0),
            ],
            stops: [0, 0.4, 0.78, 1],
          ),
        ),
        child: Stack(
          children: [
            // Soft violet glow behind the bell, as on the other dark screens.
            Positioned(
              top: -70,
              right: -60,
              child: IgnorePointer(
                child: Container(
                  width: 220,
                  height: 220,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        const Color(0xFF7C46FF).withValues(alpha: 0.45),
                        const Color(0xFF7C46FF).withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, top + 18, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              greeting,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFFCFC4FF),
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Clicks Studio',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                                height: 1.15,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.14),
                          ),
                        ),
                        child: NotificationBell(
                          messagesRepository: messagesRepository,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  search,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderSearchField extends StatelessWidget {
  const _HeaderSearchField({
    required this.controller,
    required this.onChanged,
    required this.onClear,
    required this.onTap,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const hint = Color(0xFFA9A0CC);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
    );
    return TextField(
      key: const ValueKey('home-search'),
      controller: controller,
      onTap: onTap,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      cursorColor: Colors.white,
      style: const TextStyle(color: Colors.white, fontSize: 14),
      decoration: InputDecoration(
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.10),
        hintText: 'Search services...',
        hintStyle: const TextStyle(color: hint, fontSize: 14),
        prefixIcon: const Icon(AppIcons.search, color: hint, size: 21),
        suffixIcon: ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (context, value, _) => value.text.isEmpty
              ? const SizedBox.shrink()
              : IconButton(
                  tooltip: 'Clear search',
                  onPressed: onClear,
                  icon: const Icon(AppIcons.close, color: hint, size: 19),
                ),
        ),
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(
          borderSide: const BorderSide(color: Color(0xFF9E7BFF)),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.color,
    required this.background,
  });

  final String label;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700),
    ),
  );
}

/// Shown when a search finds nothing, or a new customer has no services yet.
class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.title,
    required this.message,
    this.icon = AppIcons.search,
  });

  final String title;
  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 12),
      child: Column(
        children: [
          Icon(icon, color: colors.mutedText, size: 32),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colors.text,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.mutedText, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _SpecialistAvatar extends StatelessWidget {
  const _SpecialistAvatar({required this.specialist});

  final HomeSpecialist specialist;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 66,
    child: Column(
      children: [
        Container(
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: specialist.color, width: 2),
          ),
          child: CircleAvatar(
            radius: 24,
            backgroundImage: AssetImage(specialist.asset),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          specialist.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: context.colors.text,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(
          specialist.skill,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: context.colors.mutedText, fontSize: 9),
        ),
      ],
    ),
  );
}

class _AssistantSheet extends StatefulWidget {
  const _AssistantSheet({required this.apex, required this.service});

  final ApexSceneController apex;
  final AssistantService service;

  @override
  State<_AssistantSheet> createState() => _AssistantSheetState();
}

class _AssistantSheetState extends State<_AssistantSheet> {
  final _question = TextEditingController();
  AssistantReply? _reply;
  bool _busy = false;

  @override
  void dispose() {
    _question.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final question = _question.text.trim();
    if (question.isEmpty || _busy) return;
    setState(() => _busy = true);
    await widget.apex.thinking();
    final reply = await widget.service.answer(question);
    if (!mounted) return;
    await widget.apex.answer();
    setState(() {
      _reply = reply;
      _busy = false;
      _question.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final reply = _reply;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        14,
        16,
        MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Ask Apex',
              style: TextStyle(
                color: context.colors.text,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: context.colors.primarySoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _busy
                    ? 'Apex is thinking...'
                    : reply?.text ??
                          'Tell me what you need and I will match you with a specialist.',
                style: TextStyle(color: context.colors.text, fontSize: 14),
              ),
            ),
            if (reply != null && reply.matches.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final specialist in reply.matches)
                    Chip(
                      avatar: CircleAvatar(
                        backgroundImage: AssetImage(specialist.asset),
                      ),
                      label: Text('${specialist.name} · ${specialist.skill}'),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _question,
                    onSubmitted: (_) => _send(),
                    decoration: const InputDecoration(
                      hintText: 'Describe your project',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _busy ? null : _send,
                  style: FilledButton.styleFrom(
                    backgroundColor: context.colors.primary,
                  ),
                  child: const Text('Ask'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
