import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../orders/models/service_order.dart';
import '../../services/data/services_data.dart';
import '../models/chat_offer.dart';

/// The order a client made by accepting a custom offer: what they get, when
/// it is due and the price.
Future<void> showOfferOrder(
  BuildContext context,
  ChatOffer offer, {
  ServiceOrder? order,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  backgroundColor: context.colors.surface,
  builder: (_) => _OfferOrder(offer: offer, order: order),
);

String _number(String id) =>
    '#${(id.length > 6 ? id.substring(id.length - 6) : id).toUpperCase()}';

String _day(DateTime date) => formatOrderDate(date).split(',').first;

class _OfferOrder extends StatelessWidget {
  const _OfferOrder({required this.offer, this.order});

  final ChatOffer offer;

  /// Null for an offer accepted before orders were made automatically.
  final ServiceOrder? order;

  OrderStatus get _status => order?.status ?? OrderStatus.awaitingPayment;

  String get _message => switch (_status) {
    OrderStatus.awaitingPayment =>
      order?.paymentRequested == true
          ? 'You asked for payment details. The Clicks Team will send them '
                'in the chat.'
          : 'Waiting for your payment. The Clicks Team starts once it is '
                'confirmed.',
    OrderStatus.pending ||
    OrderStatus.inProgress => 'Paid. The Clicks Team is working on it.',
    OrderStatus.delivered => 'Your order has been delivered.',
    OrderStatus.completed => 'This order is completed.',
    OrderStatus.cancelled => 'This order was cancelled.',
  };

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final started = offer.respondedAt ?? offer.createdAt;
    // Delivery days count from the payment, not from accepting.
    final due = order?.paidAt?.add(Duration(days: offer.deliveryDays));
    final picture = servicesData
        .where((s) => s.id == offer.serviceId)
        .firstOrNull
        ?.characterImage;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: ListView(
          key: ValueKey('order-details-${offer.id}'),
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: picture == null
                      ? Container(
                          width: 56,
                          height: 56,
                          color: colors.primarySoft,
                          child: Icon(
                            Icons.receipt_long_outlined,
                            color: colors.accentText,
                          ),
                        )
                      : Image.asset(
                          picture,
                          width: 56,
                          height: 56,
                          fit: BoxFit.cover,
                          alignment: Alignment.topCenter,
                          cacheWidth: 168,
                        ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        offer.serviceTitle,
                        style: TextStyle(
                          color: colors.text,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Order ${_number(offer.id)}'
                        '${offer.specialistName.isEmpty ? '' : ' · with ${offer.specialistName}'}',
                        style: TextStyle(color: colors.mutedText, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _status.color.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(_status.icon, color: _status.color),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _message,
                      key: const ValueKey('order-message'),
                      style: TextStyle(
                        color: colors.text,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            _Heading('What you get', colors: colors),
            if (offer.description.isNotEmpty)
              Text(
                offer.description,
                style: TextStyle(
                  color: colors.text,
                  fontSize: 14,
                  height: 1.45,
                ),
              ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final item in [
                  offer.deliveryLabel,
                  if (offer.revisions > 0) offer.revisionsLabel,
                  ...offer.includes,
                ])
                  Chip(
                    avatar: Icon(
                      Icons.check_rounded,
                      size: 16,
                      color: colors.accentText,
                    ),
                    label: Text(item),
                    backgroundColor: colors.primarySoft,
                    side: BorderSide.none,
                    labelStyle: TextStyle(color: colors.text, fontSize: 12),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            _Heading('Timeline', colors: colors),
            _Line('Offer sent', _day(offer.createdAt), colors: colors),
            _Line('Accepted', _day(started), colors: colors),
            if (order?.paidAt case final paid?)
              _Line('Paid', _day(paid), colors: colors),
            _Line(
              'Expected delivery',
              due == null
                  ? '${offer.deliveryDays} ${offer.deliveryDays == 1 ? 'day' : 'days'} after payment'
                  : _day(due),
              colors: colors,
              strong: true,
              key: const ValueKey('order-due'),
            ),
            if (offer.askRequirements)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'The team will ask you for your project details in the '
                  'chat.',
                  style: TextStyle(color: colors.mutedText, fontSize: 12),
                ),
              ),
            const SizedBox(height: 20),
            _Heading('Price', colors: colors),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colors.primarySoft.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  _Line(offer.serviceTitle, offer.priceLabel, colors: colors),
                  Divider(
                    height: 20,
                    color: colors.mutedText.withValues(alpha: 0.2),
                  ),
                  _Line(
                    'Total · one payment',
                    offer.priceLabel,
                    colors: colors,
                    strong: true,
                    key: const ValueKey('order-total'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text, {required this.colors});

  final String text;
  final AppColors colors;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: TextStyle(
        color: colors.text,
        fontSize: 15,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line(
    this.label,
    this.value, {
    required this.colors,
    this.strong = false,
    super.key,
  });

  final String label;
  final String value;
  final AppColors colors;
  final bool strong;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: strong ? colors.text : colors.mutedText,
              fontWeight: strong ? FontWeight.w800 : FontWeight.w500,
              fontSize: 13.5,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: colors.text,
            fontWeight: strong ? FontWeight.w900 : FontWeight.w600,
            fontSize: strong ? 16 : 13.5,
          ),
        ),
      ],
    ),
  );
}
