import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

import '../../../core/icons/app_icons.dart';
import 'package:flutter/services.dart';

import '../../orders/data/orders_repository.dart';
import '../../orders/screens/order_confirm_sheet.dart';
import '../../orders/screens/order_detail_screen.dart';
import '../models/service_model.dart';
import '../widgets/package_card.dart';
import '../widgets/portfolio_preview.dart';
import '../widgets/service_header.dart';
import '../widgets/tag_chip.dart';
import '../../../shared/widgets/press_feedback.dart';
import '../../../shared/widgets/motion.dart';
import '../../../shared/widgets/scroll_effects.dart';

/// Reusable Service screen. Pass any [ServiceModel] and the same layout
/// shows that service's colours, tags, packages and prices.
class ServiceDetailScreen extends StatefulWidget {
  const ServiceDetailScreen({
    super.key,
    required this.service,
    this.ordersRepository,
  });

  final ServiceModel service;

  /// Where Order Now saves the order; the signed-in user's by default.
  final OrdersRepository? ordersRepository;

  @override
  State<ServiceDetailScreen> createState() => _ServiceDetailScreenState();
}

class _ServiceDetailScreenState extends State<ServiceDetailScreen> {
  late int _selectedPackage = widget.service.popularIndex;

  ServiceModel get service => widget.service;

  @override
  void dispose() {
    // Restore dark status bar icons for the light screens behind this one.
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.dark);
    super.dispose();
  }

  Future<void> _onOrder() async {
    final repository = widget.ordersRepository ?? OrdersRepository.current();
    final order = await OrderConfirmSheet.show(
      context,
      service: service,
      package: service.packages[_selectedPackage],
      repository: repository,
    );
    if (order == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OrderDetailScreen(
          orderId: order.id,
          initial: order,
          repository: repository,
        ),
      ),
    );
    // Back on the dark header.
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // White status bar icons over the dark header.
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: context.colors.surface,
        body: SingleChildScrollView(
          child: Column(
            children: [
              ServiceHeader(service: service),
              // Pull the sheet up over the header so its rounded corners
              // show the header's coloured glow behind them.
              Transform.translate(
                offset: const Offset(0, -ServiceHeader.sheetOverlap),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
                  decoration: BoxDecoration(
                    color: context.colors.surface,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(28),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FadeSlideIn(
                        child: Text(
                          service.description,
                          style: TextStyle(
                            color: context.colors.mutedText,
                            fontSize: 14,
                            height: 1.45,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      FadeSlideIn(
                        index: 1,
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final (i, tag) in service.tags.indexed)
                              PopIn(
                                key: ValueKey('tag-$i'),
                                child: TagChip(label: tag),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      FadeSlideIn(
                        index: 2,
                        child: _DeliveryInfo(
                          deliveryTime: service.deliveryTime,
                        ),
                      ),
                      const SizedBox(height: 22),
                      const FadeSlideIn(
                        index: 3,
                        child: _SectionTitle('Choose a Package'),
                      ),
                      const SizedBox(height: 12),
                      if (service.hasPackages) ...[
                        // Like the website's 1-2-3 pages: each package stops
                        // near the top and the next slides over it.
                        StickyStack(
                          children: [
                            for (var i = 0; i < service.packages.length; i++)
                              PageFlipIn(
                                index: i,
                                child: PackageCard(
                                  package: service.packages[i],
                                  isSelected: i == _selectedPackage,
                                  onTap: () =>
                                      setState(() => _selectedPackage = i),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        FadeSlideIn(
                          index: 7,
                          child: _OrderButton(
                            color: service.accentColor,
                            onPressed: _onOrder,
                          ),
                        ),
                      ] else
                        const FadeSlideIn(
                          index: 4,
                          child: _PackagesComingSoon(),
                        ),
                      const SizedBox(height: 24),
                      const FadeSlideIn(
                        index: 8,
                        child: _SectionTitle('Portfolio Preview'),
                      ),
                      const SizedBox(height: 12),
                      FadeSlideIn(
                        index: 9,
                        child: PortfolioPreview(service: service),
                      ),
                      // Keep the last row above the home indicator.
                      SizedBox(
                        height: 16 + MediaQuery.paddingOf(context).bottom,
                      ),
                    ],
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

class _DeliveryInfo extends StatelessWidget {
  const _DeliveryInfo({required this.deliveryTime});

  final String deliveryTime;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: colors.surfaceMuted,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(AppIcons.clock, size: 16, color: colors.accentText),
          const SizedBox(width: 8),
          Text(
            'Delivery: $deliveryTime',
            style: TextStyle(
              color: colors.text,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: context.colors.text,
        fontSize: 16,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _OrderButton extends StatelessWidget {
  const _OrderButton({required this.color, required this.onPressed});

  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      child: Container(
        width: double.infinity,
        height: 52,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.4),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ElevatedButton(
          onPressed: withTapHaptic(onPressed),
          style: ElevatedButton.styleFrom(
            backgroundColor: color,
            // White text on every colour, as in Figma.
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Order Now',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              SizedBox(width: 6),
              Icon(AppIcons.forward, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shown instead of packages for a service whose packages and prices are
/// not decided yet (currently Fashion & Apparel).
class _PackagesComingSoon extends StatelessWidget {
  const _PackagesComingSoon();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.surfaceMuted,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        children: [
          Icon(AppIcons.pending, color: colors.accentText),
          const SizedBox(height: 8),
          Text(
            'Packages coming soon',
            style: TextStyle(
              color: colors.text,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Packages and prices for this service will be added soon.',
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.mutedText, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
