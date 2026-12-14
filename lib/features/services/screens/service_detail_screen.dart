import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/app_shell.dart';
import '../../../app/theme.dart';
import '../../../shared/widgets/app_bottom_navigation.dart';
import '../models/service_model.dart';
import '../widgets/package_card.dart';
import '../widgets/portfolio_preview.dart';
import '../widgets/service_header.dart';
import '../widgets/tag_chip.dart';

/// Reusable Service screen. Pass any [ServiceModel] and the same layout
/// shows that service's colours, tags, packages and prices.
class ServiceDetailScreen extends StatefulWidget {
  const ServiceDetailScreen({super.key, required this.service});

  final ServiceModel service;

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

  /// Services is tab 1 in [AppBottomNavigation].
  static const _servicesTab = 1;

  void _onOrder() {
    // Ordering stays visibly pending until the backend integration.
    final package = service.packages[_selectedPackage];
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            '${package.name} package (${package.formattedPrice}) selected. '
            'Ordering is pending the backend integration.',
          ),
        ),
      );
  }

  void _onTabSelected(int index) {
    if (index == _servicesTab) {
      Navigator.of(context).maybePop();
      return;
    }
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => MainShell(initialIndex: index)),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // White status bar icons over the dark header.
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.white,
        bottomNavigationBar: AppBottomNavigation(
          currentIndex: _servicesTab,
          onSelected: _onTabSelected,
        ),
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
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(28),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        service.description,
                        style: const TextStyle(
                          color: ClicksoneColors.mutedText,
                          fontSize: 14,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final tag in service.tags) TagChip(label: tag),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _DeliveryInfo(deliveryTime: service.deliveryTime),
                      const SizedBox(height: 22),
                      const _SectionTitle('Choose a Package'),
                      const SizedBox(height: 12),
                      if (service.hasPackages) ...[
                        for (var i = 0; i < service.packages.length; i++) ...[
                          PackageCard(
                            package: service.packages[i],
                            isSelected: i == _selectedPackage,
                            onTap: () => setState(() => _selectedPackage = i),
                          ),
                          const SizedBox(height: 10),
                        ],
                        const SizedBox(height: 14),
                        _OrderButton(
                          color: service.accentColor,
                          onPressed: _onOrder,
                        ),
                      ] else
                        const _PackagesComingSoon(),
                      const SizedBox(height: 24),
                      const _SectionTitle('Portfolio Preview'),
                      const SizedBox(height: 12),
                      PortfolioPreview(service: service),
                      const SizedBox(height: 16),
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
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: ClicksoneColors.purpleSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Text('🕒', style: TextStyle(fontSize: 14)),
          const SizedBox(width: 8),
          Text(
            'Delivery: $deliveryTime',
            style: const TextStyle(
              color: ClicksoneColors.text,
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
      style: const TextStyle(
        color: ClicksoneColors.text,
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
    return Container(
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
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: const Text(
          'Order Now →',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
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
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: ClicksoneColors.purpleSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ClicksoneColors.border),
      ),
      child: const Column(
        children: [
          Icon(Icons.hourglass_empty_rounded, color: ClicksoneColors.purple),
          SizedBox(height: 8),
          Text(
            'Packages coming soon',
            style: TextStyle(
              color: ClicksoneColors.text,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'Packages and prices for this service will be added soon.',
            textAlign: TextAlign.center,
            style: TextStyle(color: ClicksoneColors.mutedText, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
