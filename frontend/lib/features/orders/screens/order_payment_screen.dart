import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/loading_dots.dart';
import '../../../shared/widgets/success_check.dart';
import '../../payments/order_payments.dart';
import '../data/orders_repository.dart';
import '../models/service_order.dart';

/// Opens the payment of an order made from a custom offer.
Future<void> openOrderPayment(
  BuildContext context, {
  required String orderId,
  required OrdersRepository repository,
  ServiceOrder? initial,
  OrderPayments? payments,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => OrderPaymentScreen(
      orderId: orderId,
      repository: repository,
      initial: initial,
      payments: payments,
    ),
  ),
);

/// The payment of one order: what it costs, then how it went. It follows the
/// order live, so it shows "Payment confirmed" as soon as it is paid.
class OrderPaymentScreen extends StatefulWidget {
  const OrderPaymentScreen({
    required this.orderId,
    required this.repository,
    this.initial,
    this.payments,
    super.key,
  });

  final String orderId;
  final OrdersRepository repository;
  final ServiceOrder? initial;

  /// Null until a card gateway is connected: the team is asked instead.
  final OrderPayments? payments;

  @override
  State<OrderPaymentScreen> createState() => _OrderPaymentScreenState();
}

class _OrderPaymentScreenState extends State<OrderPaymentScreen> {
  late final OrderPayments _payments =
      widget.payments ??
      AskTeamPayments((order) => widget.repository.requestPayment(order.id));
  late final Stream<ServiceOrder?> _order = widget.repository.watch(
    widget.orderId,
  );
  PaymentOutcome? _outcome;
  bool _busy = false;

  Future<void> _pay(ServiceOrder order) async {
    setState(() => _busy = true);
    PaymentOutcome outcome;
    try {
      outcome = await _payments.pay(order);
    } on Exception {
      outcome = PaymentOutcome.failed;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _outcome = outcome;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        title: const Text('Payment'),
        backgroundColor: colors.background,
        foregroundColor: colors.text,
        elevation: 0,
      ),
      body: SafeArea(
        child: StreamBuilder<ServiceOrder?>(
          stream: _order,
          initialData: widget.initial,
          builder: (context, snapshot) {
            final order = snapshot.data;
            if (order == null) {
              return snapshot.connectionState == ConnectionState.waiting
                  ? const LoadingView(label: 'Loading order')
                  : const _Result(
                      key: ValueKey('payment-missing'),
                      icon: Icons.search_off,
                      title: 'Order not found',
                      body: 'Please go back and try again.',
                    );
            }
            return _content(order);
          },
        ),
      ),
    );
  }

  Widget _content(ServiceOrder order) {
    if (order.isPaid) {
      return _Result(
        key: const ValueKey('payment-confirmed'),
        success: true,
        title: 'Payment confirmed',
        body:
            'We received ${order.formattedPrice} for ${order.serviceTitle}. '
            'Your order is now ${order.status.label.toLowerCase()}.',
      );
    }
    if (!order.awaitsPayment) {
      return _Result(
        key: const ValueKey('payment-closed'),
        icon: order.status.icon,
        title: 'Nothing to pay',
        body: 'This order is ${order.status.label.toLowerCase()}.',
      );
    }
    if (_outcome == PaymentOutcome.processing) {
      return const _Result(
        key: ValueKey('payment-processing'),
        icon: Icons.hourglass_top,
        title: 'Confirming your payment',
        body: 'This can take a moment. You can leave this page.',
      );
    }
    if (order.paymentRequested && !_payments.takesCards) {
      return const _Result(
        key: ValueKey('payment-requested'),
        icon: Icons.forum_outlined,
        title: 'Payment details requested',
        body:
            'Nothing has been charged. The Clicks Team will send you the '
            'payment details in the chat and start once your payment arrives.',
      );
    }
    return _Summary(
      order: order,
      takesCards: _payments.takesCards,
      busy: _busy,
      notice: switch (_outcome) {
        PaymentOutcome.failed =>
          _payments.takesCards
              ? 'The payment did not go through. Please try again.'
              : 'Could not reach the Clicks Team. Please try again.',
        PaymentOutcome.cancelled =>
          'Payment cancelled. Nothing was charged; your order is still '
              'waiting.',
        _ => null,
      },
      onPay: () => _pay(order),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.order,
    required this.takesCards,
    required this.busy,
    required this.onPay,
    this.notice,
  });

  final ServiceOrder order;
  final bool takesCards;
  final bool busy;
  final String? notice;
  final VoidCallback onPay;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    Widget line(String label, String value, {bool strong = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: colors.mutedText, fontSize: 13)),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: colors.text,
                fontSize: strong ? 18 : 13,
                fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
    return ListView(
      key: const ValueKey('payment-summary'),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            children: [
              line('Order', order.number),
              line('Service', order.serviceTitle),
              if (order.packageDetails.isNotEmpty)
                line('Includes', order.packageDetails),
              line('Delivery', '${order.deliveryTime} after payment'),
              Divider(height: 20, color: colors.border),
              line('Total', order.formattedPrice, strong: true),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (notice != null) ...[
          Text(
            notice!,
            key: const ValueKey('payment-notice'),
            style: TextStyle(color: colors.danger, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 14),
        ],
        if (!takesCards) ...[
          Text(
            'Card payment is not available yet. The Clicks Team will send you '
            'the payment details in the chat. Nothing is charged now.',
            key: const ValueKey('payment-by-team'),
            style: TextStyle(
              color: colors.mutedText,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
        ],
        SizedBox(
          height: 50,
          child: FilledButton(
            key: const ValueKey('payment-submit'),
            onPressed: busy ? null : onPay,
            child: busy
                ? LoadingDots(color: colors.mutedText)
                : Text(
                    takesCards
                        ? 'Pay ${order.formattedPrice}'
                        : 'Ask for payment details',
                  ),
          ),
        ),
      ],
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({
    required this.title,
    required this.body,
    this.icon,
    this.success = false,
    super.key,
  });

  final IconData? icon;
  final bool success;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (success)
              const SuccessCheck()
            else
              Icon(icon, size: 52, color: colors.accentText),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colors.text,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              body,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colors.mutedText,
                fontSize: 14,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 22),
            FilledButton(
              key: const ValueKey('payment-done'),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }
}
