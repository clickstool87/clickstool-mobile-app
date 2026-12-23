import 'package:flutter/material.dart';
import '../../../core/theme/page_transitions.dart';
import 'package:flutter/services.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../messages/data/messages_repository.dart';
import '../../messages/widgets/messages_header.dart';
import '../../services/data/services_data.dart';
import '../data/orders_repository.dart';
import '../models/service_order.dart';
import 'order_detail_screen.dart';
import '../../../shared/widgets/loading_dots.dart';
import '../../../shared/widgets/motion.dart';

/// The customer's orders, newest first, with their status.
class MyOrdersScreen extends StatelessWidget {
  const MyOrdersScreen({
    required this.repository,
    this.messagesRepository,
    super.key,
  });

  final OrdersRepository repository;
  final MessagesRepository? messagesRepository;

  void _open(BuildContext context, ServiceOrder order) {
    Navigator.of(context).push(
      expandRoute<void>(
        context,
        (_) => OrderDetailScreen(
          orderId: order.id,
          initial: order,
          repository: repository,
          messagesRepository: messagesRepository,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: colors.background,
        body: StreamBuilder<List<ServiceOrder>>(
          stream: repository.watchMine(),
          builder: (context, snapshot) {
            final orders = snapshot.data;
            final active = orders
                ?.where(
                  (o) =>
                      o.status != OrderStatus.completed &&
                      o.status != OrderStatus.cancelled,
                )
                .length;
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
                            const WordReveal(
                              'My Orders',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            if (active == null)
                              const LoadingDots(
                                color: Color(0xFFE2DAFF),
                                size: 5,
                              )
                            else
                              CountUp(
                                value: active,
                                builder: (context, shown) => Text(
                                  active == 0
                                      ? 'No active orders'
                                      : '$shown active',
                                  style: const TextStyle(
                                    color: Color(0xFFE2DAFF),
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: snapshot.hasError
                      ? _Message(
                          icon: AppIcons.orders,
                          title: 'Orders could not be loaded',
                          body: 'Check your connection and try again.',
                        )
                      : orders == null
                      ? const SkeletonList(
                          round: false,
                          chip: true,
                          label: 'Loading your orders',
                        )
                      : orders.isEmpty
                      ? _Message(
                          icon: AppIcons.orders,
                          title: 'No orders yet',
                          body:
                              'Open a service on the Services tab, pick a package and tap Order Now.',
                          demo: repository.isDemo,
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                          itemCount: orders.length + 1,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            if (index == 0) {
                              return repository.isDemo
                                  ? const DemoOrdersNote()
                                  : const SizedBox.shrink();
                            }
                            final order = orders[index - 1];
                            return FadeSlideIn(
                              index: index - 1,
                              child: OrderTile(
                                order: order,
                                onTap: () => _open(context, order),
                              ),
                            );
                          },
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

class OrderTile extends StatelessWidget {
  const OrderTile({required this.order, required this.onTap, super.key});

  final ServiceOrder order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final service = servicesData.where((s) => s.id == order.serviceId);
    final accent = service.isEmpty ? colors.primary : service.first.accentColor;
    final icon = service.isEmpty ? AppIcons.orders : service.first.icon;
    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        key: ValueKey('order-${order.id}'),
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: colors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.serviceTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${order.packageName} · ${order.formattedPrice} · ${order.number}',
                      style: TextStyle(color: colors.mutedText, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OrderStatusChip(status: order.status),
            ],
          ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.body,
    this.demo = false,
  });

  final IconData icon;
  final String title;
  final String body;
  final bool demo;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 44, color: colors.accentText),
            const SizedBox(height: 12),
            Text(
              title,
              style: TextStyle(
                color: colors.text,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              body,
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.mutedText, fontSize: 13),
            ),
            if (demo) ...[const SizedBox(height: 16), const DemoOrdersNote()],
          ],
        ),
      ),
    );
  }
}
