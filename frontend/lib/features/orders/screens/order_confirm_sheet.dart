import 'package:flutter/material.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../services/models/service_model.dart';
import '../../services/theme/service_colors.dart';
import '../data/orders_repository.dart';
import '../models/service_order.dart';
import '../../../shared/widgets/app_alert.dart';
import '../../../shared/widgets/loading_dots.dart';
import '../../../shared/widgets/keyboard.dart';
import '../../../shared/widgets/press_feedback.dart';
import '../../../shared/widgets/success_check.dart';

/// Order Now: shows the chosen package and asks for the brief, then places
/// the order. Pops with the new [ServiceOrder], or null if closed.
class OrderConfirmSheet extends StatefulWidget {
  const OrderConfirmSheet({
    required this.service,
    required this.package,
    required this.repository,
    super.key,
  });

  final ServiceModel service;
  final ServicePackage package;
  final OrdersRepository repository;

  static Future<ServiceOrder?> show(
    BuildContext context, {
    required ServiceModel service,
    required ServicePackage package,
    required OrdersRepository repository,
  }) => showModalBottomSheet<ServiceOrder>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => OrderConfirmSheet(
      service: service,
      package: package,
      repository: repository,
    ),
  );

  @override
  State<OrderConfirmSheet> createState() => _OrderConfirmSheetState();
}

class _OrderConfirmSheetState extends State<OrderConfirmSheet> {
  static const maxRequirements = 2000;

  final _requirements = TextEditingController();
  bool _placing = false;
  String? _error;

  @override
  void dispose() {
    _requirements.dispose();
    super.dispose();
  }

  Future<void> _place() async {
    if (_placing) return;
    setState(() {
      _placing = true;
      _error = null;
    });
    final service = widget.service;
    final package = widget.package;
    try {
      final order = await widget.repository.place(
        OrderRequest(
          serviceId: service.id,
          serviceTitle: service.title,
          specialistName: service.characterName,
          packageId: package.id,
          packageName: package.name,
          packageDetails: package.details,
          price: package.price,
          deliveryTime: service.deliveryTime,
          requirements: _requirements.text.trim(),
        ),
      );
      if (!mounted) return;
      await showSuccess(
        context,
        title: 'Order placed',
        message: 'The team will confirm the details in your chat.',
      );
      if (mounted) Navigator.of(context).pop(order);
    } on Exception {
      if (mounted) {
        setState(() {
          _placing = false;
          _error = 'Your order could not be placed. Please try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final service = widget.service;
    final package = widget.package;
    final accent = service.accentColor;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Confirm your order',
                  style: TextStyle(
                    color: colors.text,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Check the details and tell ${service.characterName} what you need.',
                  style: TextStyle(color: colors.mutedText, fontSize: 13),
                ),
                const SizedBox(height: 16),
                _Summary(service: service, package: package),
                const SizedBox(height: 16),
                Text(
                  'Your requirements',
                  style: TextStyle(
                    color: colors.text,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  key: const ValueKey('order-requirements'),
                  controller: _requirements,
                  onTapOutside: dismissKeyboard,
                  minLines: 3,
                  maxLines: 6,
                  maxLength: maxRequirements,
                  textCapitalization: TextCapitalization.sentences,
                  style: TextStyle(color: colors.text, fontSize: 14),
                  decoration: InputDecoration(
                    hintText:
                        'Your brand, colours you like, links, deadline... (optional)',
                    hintStyle: TextStyle(color: colors.mutedText, fontSize: 13),
                    filled: true,
                    fillColor: colors.field,
                    contentPadding: const EdgeInsets.all(14),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: colors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: colors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: accent, width: 1.5),
                    ),
                  ),
                ),
                if (widget.repository.isDemo) ...[
                  const SizedBox(height: 4),
                  _Note(
                    key: const ValueKey('order-demo-note'),
                    text:
                        'Demo order: it is kept on this phone only until Firebase sign-in is turned on.',
                    color: colors.warning,
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  AppAlertBanner(message: _error!),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    key: const ValueKey('place-order'),
                    onPressed: _placing ? null : withTapHaptic(_place),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: readableOn(accent),
                      disabledBackgroundColor: accent.withValues(alpha: 0.5),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          _placing
                              ? 'Placing order'
                              : 'Place order · ${package.formattedPrice}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (_placing) ...[
                          const SizedBox(width: 8),
                          const LoadingDots(color: Colors.white, size: 6),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Center(
                  child: Text(
                    'No payment now. The team confirms the details in your order chat.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: colors.mutedText, fontSize: 11),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.service, required this.package});

  final ServiceModel service;
  final ServicePackage package;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final accent = service.accentColor;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surfaceMuted,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(service.icon, color: accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      service.title,
                      style: TextStyle(
                        color: colors.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'with ${service.characterName}',
                      style: TextStyle(color: colors.mutedText, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: colors.border),
          const SizedBox(height: 12),
          _Row(label: 'Package', value: package.name),
          _Row(label: 'Includes', value: package.details),
          _Row(label: 'Delivery', value: service.deliveryTime),
          _Row(label: 'Price', value: package.formattedPrice, strong: true),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value, this.strong = false});

  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: TextStyle(color: colors.mutedText, fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: strong ? colors.accentText : colors.text,
                fontSize: strong ? 16 : 13,
                fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.text, required this.color, super.key});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(AppIcons.pending, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: context.colors.text,
                fontSize: 12,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
