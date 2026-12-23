import 'package:flutter/material.dart';

import '../../../core/theme/page_transitions.dart';
import 'package:flutter/services.dart';

import '../../../app/theme.dart';
import '../../../core/firebase/cloud_user.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_alert.dart';
import '../../../shared/widgets/loading_dots.dart';
import '../../auth/data/auth_repository.dart';
import '../../messages/data/messages_repository.dart';
import '../../orders/data/orders_repository.dart';
import '../../orders/models/service_order.dart';
import '../../orders/screens/order_detail_screen.dart';
import '../../services/data/services_data.dart';
import '../../services/models/service_model.dart';
import '../data/profile_repository.dart';
import '../models/profile.dart';
import '../models/profile_service.dart';
import 'about_credits_screen.dart';
import 'settings_screen.dart';
import '../../../shared/widgets/press_feedback.dart';
import '../../../shared/widgets/motion.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    this.onOpenMessages,
    this.repository,
    this.authRepository,
    this.messagesRepository,
    this.ordersRepository,
    this.onSignOut,
    this.onDeleteAccount,
    super.key,
  });

  final VoidCallback? onOpenMessages;
  final ProfileRepository? repository;

  /// Settings uses these for Change Password, Get Help and Logout.
  final AuthRepository? authRepository;
  final MessagesRepository? messagesRepository;

  /// Where Active Services come from: the customer's open orders.
  /// Defaults to [OrdersRepository.current].
  final OrdersRepository? ordersRepository;
  final Future<void> Function()? onSignOut;
  final Future<void> Function({String? password})? onDeleteAccount;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Profile? _profile;
  String? _error;
  late final OrdersRepository _orders =
      widget.ordersRepository ?? OrdersRepository.current();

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

  /// Only the offline demo (no account) shows the sample profile. A signed-in
  /// person always sees their own name, even while it loads.
  Profile? get _shown {
    final loaded = _profile;
    if (loaded != null || widget.repository == null) return loaded;
    final preview = cloudUserPreview();
    return Profile(
      id: 0,
      name: preview?.name ?? '',
      email: preview?.email ?? '',
      location: '',
      services: const [],
    );
  }

  void _openSettings(BuildContext context) {
    final profile = _shown;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(
          name: profile?.name ?? 'Ayesha Khan',
          email: profile?.email ?? 'ayesha.khan@example.com',
          authRepository: widget.authRepository,
          messagesRepository: widget.messagesRepository,
          onSignOut: widget.onSignOut,
          onDeleteAccount: widget.onDeleteAccount,
        ),
      ),
    );
  }

  void _openOrder(BuildContext context, ServiceOrder order) {
    Navigator.of(context).push(
      expandRoute<void>(
        context,
        (_) => OrderDetailScreen(
          orderId: order.id,
          repository: _orders,
          initial: order,
          messagesRepository: widget.messagesRepository,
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
    if (widget.repository != null && _profile == null) {
      return Scaffold(
        backgroundColor: context.colors.background,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppAlertBanner(
                  message: _error ?? 'Could not load your profile.',
                ),
                const SizedBox(height: 14),
                TextButton(
                  onPressed: () {
                    setState(() => _error = null);
                    _load();
                  },
                  child: const Text('Try again'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final profile = _shown;
    // White status bar icons over the dark header.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: context.colors.background,
        // The header runs up under the status bar; it adds that height itself.
        body: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: _ProfileHeader(
                key: const ValueKey('profile-header'),
                profile: profile,
                onSettings: () => _openSettings(context),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
              sliver: SliverToBoxAdapter(
                child: StreamBuilder<List<ServiceOrder>>(
                  stream: _orders.watchMine(),
                  builder: (context, snapshot) => _activeServices(
                    context,
                    orders: snapshot.data,
                    waiting:
                        snapshot.connectionState == ConnectionState.waiting,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Active Services lists the customer's open orders (not yet completed or
  /// cancelled). On the demo backend with no orders yet it shows labelled
  /// sample services instead, so the screen is not empty.
  Widget _activeServices(
    BuildContext context, {
    required List<ServiceOrder>? orders,
    required bool waiting,
  }) {
    final active = orders
        ?.where(
          (o) =>
              o.status != OrderStatus.completed &&
              o.status != OrderStatus.cancelled,
        )
        .toList();
    // Sample services only in the offline demo (no backend). A signed-in
    // user sees only their own orders.
    final offline = widget.repository == null;
    final showSamples = offline && (active == null || active.isEmpty);
    final isDemo = offline;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Active Services',
                style: TextStyle(
                  color: context.colors.text,
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (isDemo)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: context.colors.primarySoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'DEMO DATA',
                  style: TextStyle(
                    color: context.colors.accentText,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AppAlertBanner(message: _error!),
          ),
        if (waiting && orders == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(child: LoadingDots(size: 9)),
          )
        else if (showSamples)
          for (final (i, service) in demoProfileServices.indexed) ...[
            FadeSlideIn(
              index: i,
              child: ProfileServiceRow(service: service),
            ),
            const SizedBox(height: 12),
          ]
        else if (active!.isEmpty)
          _NoActiveServices()
        else
          for (final (i, order) in active.indexed) ...[
            FadeSlideIn(
              index: i,
              child: ProfileServiceRow(
                key: ValueKey('profile-order-${order.id}'),
                serviceId: order.serviceId,
                service: ProfileService(
                  name: order.serviceTitle,
                  price: '${order.packageName} · ${order.formattedPrice}',
                  status: order.status.label,
                  icon: '',
                  statusColor: order.status.color.toARGB32(),
                ),
                onTap: () => _openOrder(context, order),
              ),
            ),
            const SizedBox(height: 12),
          ],
        const SizedBox(height: 12),
        Center(
          child: TextButton.icon(
            key: const ValueKey('profile-about-credits'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const AboutCreditsScreen(),
              ),
            ),
            style: TextButton.styleFrom(
              foregroundColor: context.colors.mutedText,
            ),
            icon: const Icon(AppIcons.info, size: 18),
            label: const Text('About / Credits'),
          ),
        ),
      ],
    );
  }
}

class _NoActiveServices extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
    decoration: BoxDecoration(
      color: context.colors.surface,
      borderRadius: BorderRadius.circular(16),
      border: context.colors.edgeBorder,
    ),
    child: Column(
      children: [
        Icon(AppIcons.orders, color: context.colors.mutedText, size: 30),
        const SizedBox(height: 10),
        Text(
          'No active services yet',
          style: TextStyle(
            color: context.colors.text,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Services you order will show here.',
          textAlign: TextAlign.center,
          style: TextStyle(color: context.colors.mutedText, fontSize: 14),
        ),
      ],
    ),
  );
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.onSettings, this.profile, super.key});

  final VoidCallback onSettings;
  final Profile? profile;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final name = profile?.name ?? 'Ayesha Khan';
    final email = profile?.email ?? 'ayesha.khan@example.com';
    final location = (profile?.location ?? 'Lahore, Pakistan').trim();
    final details = [email, if (location.isNotEmpty) location].join('  ·  ');
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(24, top + 8, 24, 26),
      // Dark header with a straight bottom edge, as in Figma.
      decoration: const BoxDecoration(
        gradient: ClicksoneColors.pageHeaderGradient,
      ),
      child: ScrollFadeHeader(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Tooltip(
                message: 'Settings',
                child: Material(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: withSelectHaptic(onSettings),
                    child: const SizedBox(
                      width: 40,
                      height: 40,
                      child: Icon(
                        AppIcons.settings,
                        color: Colors.white,
                        size: 21,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: ClicksoneColors.purple,
                    border: Border.all(
                      color: const Color(0xFFF5D547),
                      width: 3,
                    ),
                  ),
                  child: Center(
                    child: Text(
                      profileInitials(name),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 32,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: -2,
                  bottom: 2,
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: const Color(0xFF4FD1A5),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFF1B1245),
                        width: 2,
                      ),
                    ),
                    child: const Icon(
                      AppIcons.check,
                      color: Colors.white,
                      size: 15,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              name,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 23,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              details,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFFD9D3E6), fontSize: 14),
            ),
            if (profile == null) ...[
              const SizedBox(height: 6),
              const Text(
                'DEMO PROFILE',
                style: TextStyle(
                  color: Color(0xFFB8B0CC),
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.7,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class ProfileServiceRow extends StatelessWidget {
  const ProfileServiceRow({
    required this.service,
    this.serviceId,
    this.onTap,
    super.key,
  });

  final ProfileService service;

  /// The ordered service's id, so the row gets that service's icon/colour.
  final String? serviceId;

  /// Opens the order behind this row, when there is one.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final statusColor = Color(service.statusColor);
    return Material(
      color: context.colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: context.colors.edgeSide,
      ),
      shadowColor: const Color(0xFF39206D).withValues(alpha: 0.12),
      elevation: 2,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: withSelectHaptic(onTap),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: profileServiceColor(service.name, id: serviceId),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  profileServiceIcon(service.name, id: serviceId),
                  color: Colors.white,
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      service.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.colors.text,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      service.price,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.colors.mutedText,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  service.status,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The service a row is about, found by its id or title, so Profile shows
/// the same icon and colour as the Service page and Orders.
ServiceModel? serviceFor({String? id, required String name}) {
  final n = name.toLowerCase().trim();
  for (final service in servicesData) {
    if (service.id == id || service.title.toLowerCase() == n) return service;
  }
  return null;
}

/// The tile colour for a service row: the service's own colour.
Color profileServiceColor(String name, {String? id}) =>
    serviceFor(id: id, name: name)?.accentColor ?? const Color(0xFF8A5CFF);

/// The icon for a service row: the service's own icon (no text symbols or
/// emojis). Falls back to a match on the name for older data.
IconData profileServiceIcon(String name, {String? id}) {
  final service = serviceFor(id: id, name: name);
  if (service != null) return service.icon;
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
