import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/firebase/cloud_user.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../messages/data/firestore_messages_repository.dart';
import '../../messages/data/messages_repository.dart';
import '../../messages/models/conversation.dart';
import '../../messages/screens/conversation_detail_screen.dart';
import '../../messages/widgets/messages_header.dart';
import '../data/orders_repository.dart';
import '../models/service_order.dart';
import 'order_payment_screen.dart';
import '../../../shared/widgets/app_alert.dart';
import '../../../shared/widgets/loading_dots.dart';
import '../../../shared/widgets/motion.dart';

/// One order: package, price, brief, status timeline and its chat.
class OrderDetailScreen extends StatelessWidget {
  const OrderDetailScreen({
    required this.orderId,
    required this.repository,
    this.initial,
    this.messagesRepository,
    super.key,
  });

  final String orderId;
  final OrdersRepository repository;

  /// Shown until the backend answers (e.g. right after placing it).
  final ServiceOrder? initial;

  /// Opens the Clicks Team chat for demo orders.
  final MessagesRepository? messagesRepository;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: colors.background,
        body: StreamBuilder<ServiceOrder?>(
          stream: repository.watch(orderId),
          initialData: initial,
          builder: (context, snapshot) {
            final order = snapshot.data;
            return Column(
              children: [
                MessagesHeader(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    MediaQuery.paddingOf(context).top + 12,
                    16,
                    20,
                  ),
                  child: Row(
                    children: [
                      const HeaderBackButton(),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              order == null ? 'Order' : 'Order ${order.number}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (order != null)
                              Text(
                                'Placed ${formatOrderDate(order.createdAt)}',
                                style: const TextStyle(
                                  color: Color(0xFFE2DAFF),
                                  fontSize: 11,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: order == null
                      ? snapshot.connectionState == ConnectionState.waiting
                            ? const LoadingView(label: 'Loading order')
                            : Center(
                                child: Text(
                                  'This order could not be found.',
                                  style: TextStyle(color: colors.mutedText),
                                ),
                              )
                      : _OrderBody(
                          order: order,
                          repository: repository,
                          messagesRepository: messagesRepository,
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _OrderBody extends StatelessWidget {
  const _OrderBody({
    required this.order,
    required this.repository,
    this.messagesRepository,
  });

  final ServiceOrder order;
  final OrdersRepository repository;
  final MessagesRepository? messagesRepository;

  Future<void> _cancel(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel this order?'),
        content: const Text(
          'The team will not start work on it. You can place a new order any time.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep order'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Cancel order'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await repository.cancel(order.id);
    } on Exception {
      if (!context.mounted) return;
      showAppAlert(
        context,
        'The order could not be cancelled. Please try again.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      children: [
        if (order.isDemo) const DemoOrdersNote(),
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      order.serviceTitle,
                      style: TextStyle(
                        color: colors.text,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  OrderStatusChip(status: order.status),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'with ${order.specialistName}',
                style: TextStyle(color: colors.mutedText, fontSize: 12),
              ),
              const SizedBox(height: 12),
              Divider(height: 1, color: colors.border),
              const SizedBox(height: 8),
              _Detail(label: 'Package', value: order.packageName),
              _Detail(label: 'Includes', value: order.packageDetails),
              _Detail(label: 'Delivery', value: order.deliveryTime),
              _Detail(
                label: 'Price',
                value: order.formattedPrice,
                strong: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (order.awaitsPayment) ...[
          _Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  order.paymentRequested
                      ? 'You asked for payment details. The Clicks Team will '
                            'send them in the chat.'
                      : 'The Clicks Team starts once your payment is '
                            'confirmed.',
                  style: TextStyle(
                    color: colors.text,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  key: const ValueKey('order-pay'),
                  onPressed: () => openOrderPayment(
                    context,
                    orderId: order.id,
                    initial: order,
                    repository: repository,
                  ),
                  child: Text('Pay ${order.formattedPrice}'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        _Card(
          child: _Timeline(status: order.status, steps: order.steps),
        ),
        const SizedBox(height: 14),
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Your requirements',
                style: TextStyle(
                  color: colors.text,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                order.requirements.isEmpty
                    ? 'No requirements added. You can send them in the chat.'
                    : order.requirements,
                style: TextStyle(
                  color: order.requirements.isEmpty
                      ? colors.mutedText
                      : colors.text,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        SizedBox(
          height: 50,
          child: ElevatedButton.icon(
            key: const ValueKey('order-open-chat'),
            onPressed: () => openOrderChat(
              context,
              order,
              messagesRepository: messagesRepository,
            ),
            icon: const Icon(AppIcons.chat, size: 18),
            label: const Text(
              'Open chat',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: colors.primary,
              foregroundColor: colors.onPrimary,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
        if (order.canCancel) ...[
          const SizedBox(height: 8),
          TextButton(
            key: const ValueKey('order-cancel'),
            onPressed: () => _cancel(context),
            style: TextButton.styleFrom(foregroundColor: colors.danger),
            child: const Text('Cancel order'),
          ),
        ],
      ],
    );
  }
}

/// Opens the order's chat: its own Firestore chat, or for demo orders the
/// Clicks Team chat.
Future<void> openOrderChat(
  BuildContext context,
  ServiceOrder order, {
  MessagesRepository? messagesRepository,
}) async {
  messagesRepository ??= MessagesRepository.current;
  Conversation conversation;
  MessagesRepository? repository;
  final conversationId = order.conversationId;
  if (conversationId != null && !order.isDemo) {
    final uid = cloudUserId();
    repository = messagesRepository is FirestoreMessagesRepository
        ? messagesRepository
        : (uid == null
              ? null
              : FirestoreMessagesRepository(FirebaseFirestore.instance, uid));
    conversation = Conversation(
      id: conversationId,
      name: '${order.serviceTitle}: ${order.packageName}',
      preview: '',
      timestamp: '',
      unreadCount: 0,
      avatarLabel: 'C',
      isDemo: false,
      kind: 'team',
    );
  } else {
    conversation = demoConversations.first;
    repository = messagesRepository;
    if (repository != null) {
      try {
        final live = await repository.list();
        if (live.isNotEmpty) conversation = live.first;
      } on Exception {
        repository = null;
      }
    }
  }
  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ConversationDetailScreen(
        conversation: conversation,
        repository: conversation.isDemo ? null : repository,
      ),
    ),
  );
}

class OrderStatusChip extends StatelessWidget {
  const OrderStatusChip({required this.status, super.key});

  final OrderStatus status;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: status.color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          color: context.colors.isDark
              ? Color.lerp(status.color, Colors.white, 0.35)
              : status.color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Says that orders are kept on this phone only.
class DemoOrdersNote extends StatelessWidget {
  const DemoOrdersNote({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        'Demo orders: kept on this phone only until Firebase sign-in is turned on.',
        key: const ValueKey('orders-demo-label'),
        style: TextStyle(color: colors.mutedText, fontSize: 11),
      ),
    );
  }
}

class _Timeline extends StatelessWidget {
  const _Timeline({required this.status, required this.steps});

  final OrderStatus status;
  final List<OrderStatus> steps;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    if (status == OrderStatus.cancelled) {
      return Row(
        children: [
          Icon(status.icon, color: status.color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'This order was cancelled.',
              style: TextStyle(color: colors.text, fontSize: 14),
            ),
          ),
        ],
      );
    }
    final reached = steps.indexOf(status);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Progress',
          style: TextStyle(
            color: colors.text,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        for (final (i, step) in steps.indexed)
          FadeSlideIn(
            index: i,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  // Reached steps fill with their colour one after another;
                  // the current one pulses softly.
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: i <= reached ? 1 : 0),
                    duration: Duration(milliseconds: 300 + 120 * i),
                    curve: AppMotion.enter,
                    builder: (context, filled, _) {
                      final circle = Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color.lerp(
                            colors.surfaceMuted,
                            step.color.withValues(alpha: 0.16),
                            filled,
                          ),
                        ),
                        child: Icon(
                          step.icon,
                          size: 15,
                          color: Color.lerp(
                            colors.mutedText,
                            step.color,
                            filled,
                          ),
                        ),
                      );
                      return i == reached
                          ? Pulse(color: step.color, child: circle)
                          : circle;
                    },
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      step.label,
                      style: TextStyle(
                        color: i <= reached ? colors.text : colors.mutedText,
                        fontSize: 13,
                        fontWeight: i == reached
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                  if (i == reached)
                    Text(
                      'Now',
                      style: TextStyle(
                        color: colors.accentText,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
      child: child,
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({
    required this.label,
    required this.value,
    this.strong = false,
  });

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
