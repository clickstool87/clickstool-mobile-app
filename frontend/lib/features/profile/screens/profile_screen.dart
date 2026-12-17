import 'package:flutter/material.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';

import '../../auth/data/auth_repository.dart';
import '../../messages/data/messages_repository.dart';
import '../../orders/data/orders_repository.dart';
import '../../orders/screens/my_orders_screen.dart';
import '../data/profile_repository.dart';
import '../models/profile.dart';
import '../models/profile_service.dart';
import 'settings_screen.dart';
import 'about_credits_screen.dart';
import '../../../shared/widgets/app_alert.dart';
import '../../../shared/widgets/loading_dots.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    this.onOpenMessages,
    this.repository,
    this.authRepository,
    this.messagesRepository,
    this.onSignOut,
    super.key,
  });

  final VoidCallback? onOpenMessages;
  final ProfileRepository? repository;

  /// Settings uses these for Change Password, Get Help and Logout.
  final AuthRepository? authRepository;
  final MessagesRepository? messagesRepository;
  final Future<void> Function()? onSignOut;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Profile? _profile;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.repository != null) _load();
  }

  Future<void> _load() async {
    try {
      final profile = await widget.repository!.fetch();
      if (mounted) setState(() => _profile = profile);
    } on Exception catch (error) {
      if (mounted) setState(() => _error = friendlyError(error));
    }
  }

  void _openSettings(BuildContext context) {
    final profile = _profile;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(
          name: profile?.name ?? 'Ayesha Khan',
          email: profile?.email ?? 'ayesha.khan@example.com',
          authRepository: widget.authRepository,
          messagesRepository: widget.messagesRepository,
          onSignOut: widget.onSignOut,
        ),
      ),
    );
  }

  bool get _loading =>
      widget.repository != null && _profile == null && _error == null;

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: context.colors.background,
        body: const LoadingView(label: 'Loading your profile'),
      );
    }
    final profile = _profile;
    final services = profile?.services ?? demoProfileServices;
    return Scaffold(
      backgroundColor: context.colors.background,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: _ProfileHeader(
                profile: profile,
                onSettings: () => _openSettings(context),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Active Services',
                          style: TextStyle(
                            color: context.colors.text,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: context.colors.primarySoft,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          profile == null ? 'DEMO DATA' : 'LIVE DATA',
                          style: TextStyle(
                            color: context.colors.accentText,
                            fontSize: 8,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 13),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: AppAlertBanner(message: _error!),
                    ),
                  for (final service in services) ...[
                    ProfileServiceRow(service: service),
                    const SizedBox(height: 10),
                  ],
                  const SizedBox(height: 3),
                  Center(
                    child: Text(
                      profile == null
                          ? 'Service details are sample values until the profile backend is connected.'
                          : 'Services loaded from the local Clicksone API.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: context.colors.mutedText,
                        fontSize: 9,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    key: const ValueKey('profile-my-orders'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => MyOrdersScreen(
                          repository: OrdersRepository.current(),
                          messagesRepository: widget.messagesRepository,
                        ),
                      ),
                    ),
                    icon: const Icon(AppIcons.orders),
                    label: const Text('My Orders'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    key: const ValueKey('profile-about-credits'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AboutCreditsScreen(),
                      ),
                    ),
                    icon: const Icon(Icons.info_outline),
                    label: const Text('About / Credits'),
                  ),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.onSettings, this.profile});

  final VoidCallback onSettings;
  final Profile? profile;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 17, 20, 28),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2F187A), Color(0xFF6732FF)],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Profile',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                onPressed: onSettings,
                tooltip: 'Settings',
                icon: const Icon(AppIcons.settings, color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 17),
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 82,
                height: 82,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.25),
                  border: Border.all(color: Colors.white, width: 3),
                ),
                child: Center(
                  child: Text(
                    profileInitials(profile?.name ?? 'Ayesha Khan'),
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 0,
                bottom: 2,
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: const Color(0xFF37B980),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            profile?.name ?? 'Ayesha Khan',
            style: TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            profile?.email ?? 'ayesha.khan@example.com',
            style: TextStyle(color: Color(0xFFE2DAFF), fontSize: 11),
          ),
          const SizedBox(height: 5),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(AppIcons.location, color: Color(0xFFE2DAFF), size: 14),
              SizedBox(width: 3),
              Text(
                profile?.location ?? 'Lahore, Pakistan',
                style: TextStyle(color: Color(0xFFE2DAFF), fontSize: 10),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            profile == null ? 'DEMO PROFILE' : 'LIVE PROFILE',
            style: TextStyle(
              color: Color(0xFFE2DAFF),
              fontSize: 8,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
            ),
          ),
        ],
      ),
    );
  }
}

class ProfileServiceRow extends StatelessWidget {
  const ProfileServiceRow({required this.service, super.key});

  final ProfileService service;

  @override
  Widget build(BuildContext context) {
    final statusColor = Color(service.statusColor);
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF39206D).withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: context.colors.primarySoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              profileServiceIcon(service.name),
              color: context.colors.accentText,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  service.name,
                  style: TextStyle(
                    color: context.colors.text,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  service.price,
                  style: TextStyle(
                    color: context.colors.mutedText,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              service.status,
              style: TextStyle(
                color: statusColor,
                fontSize: 9,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The icon for a service row, picked from its name so it matches the
/// Services screen (no text symbols or emojis).
IconData profileServiceIcon(String name) {
  final n = name.toLowerCase();
  if (n.contains('logo') || n.contains('brand')) return AppIcons.branding;
  if (n.contains('web')) return AppIcons.website;
  if (n.contains('social')) return AppIcons.socialMedia;
  if (n.contains('video')) return AppIcons.video;
  if (n.contains('motion')) return AppIcons.motion;
  if (n.contains('ui') || n.contains('ux')) return AppIcons.uiUx;
  if (n.contains('presentation')) return AppIcons.presentation;
  if (n.contains('print')) return AppIcons.print;
  if (n.contains('illustration')) return AppIcons.illustration;
  if (n.contains('advert') || n.contains('marketing')) {
    return AppIcons.advertising;
  }
  if (n.contains('commerce')) return AppIcons.ecommerce;
  if (n.contains('newsletter') || n.contains('email')) {
    return AppIcons.newsletter;
  }
  if (n.contains('fashion')) return AppIcons.fashion;
  return AppIcons.graphic;
}

/// Up to two capital letters from a name, e.g. "Zainab Test" -> "ZT".
String profileInitials(String name) {
  final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  final letters = words.take(2).map((w) => w[0].toUpperCase()).join();
  return letters.isEmpty ? '?' : letters;
}
