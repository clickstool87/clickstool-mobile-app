import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../data/csr_models.dart';
import 'csr_shell.dart';
import 'csr_widgets.dart';

/// Every order, newest first. The CSR changes an order's status from its
/// status menu; the client sees it in the app at once.
class OrdersPage extends StatefulWidget {
  const OrdersPage({
    required this.data,
    required this.onSetStatus,
    required this.onOpenChat,
    required this.onOpenClient,
    super.key,
  });

  final CsrData data;
  final void Function(CsrOrder order, OrderStatus status) onSetStatus;
  final ValueChanged<String> onOpenChat;
  final ValueChanged<String> onOpenClient;

  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  OrderStatus? _filter;
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final query = _search.trim().toLowerCase();
    final orders = [
      for (final order in data.orders)
        if ((_filter == null || order.order.status == _filter) &&
            (query.isEmpty ||
                '${data.orderLabel(order)} ${order.order.serviceTitle} '
                        '${order.order.packageName}'
                    .toLowerCase()
                    .contains(query)))
          order,
    ];
    final wide = MediaQuery.sizeOf(context).width >= 760;
    return ListView(
      padding: EdgeInsets.symmetric(horizontal: wide ? 40 : 16, vertical: 24),
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const ValueKey('orders-search'),
                onChanged: (text) => setState(() => _search = text),
                decoration: const InputDecoration(
                  hintText: 'Search client, order or service',
                  prefixIcon: Icon(Icons.search),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 12),
            DecoratedBox(
              decoration: BoxDecoration(
                color: ClicksoneColors.purpleSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<OrderStatus?>(
                    key: const ValueKey('orders-filter'),
                    value: _filter,
                    borderRadius: BorderRadius.circular(12),
                    onChanged: (status) => setState(() => _filter = status),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('All orders'),
                      ),
                      for (final status in OrderStatus.values)
                        DropdownMenuItem(
                          value: status,
                          child: Text(status.label),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Panel(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              if (orders.isEmpty) const EmptyNote('No orders found.'),
              for (final (i, order) in orders.indexed) ...[
                if (i > 0) const Divider(height: 1, color: Color(0xFFF0ECF8)),
                OrderRow(
                  order: order,
                  label: data.orderLabel(order),
                  onSetStatus: widget.onSetStatus,
                  onOpenChat: widget.onOpenChat,
                  onOpenClient: () => widget.onOpenClient(order.userId),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// One order on one line: what was bought, by whom, its price and status.
class OrderRow extends StatelessWidget {
  const OrderRow({
    required this.order,
    required this.label,
    required this.onSetStatus,
    required this.onOpenChat,
    this.onOpenClient,
    super.key,
  });

  final CsrOrder order;

  /// The client and order number, e.g. "Zainab {#A1B2C3}".
  final String label;
  final void Function(CsrOrder order, OrderStatus status) onSetStatus;
  final ValueChanged<String> onOpenChat;
  final VoidCallback? onOpenClient;

  @override
  Widget build(BuildContext context) {
    final o = order.order;
    final chat = o.conversationId;
    return InkWell(
      onTap: onOpenClient,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 8, 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${o.serviceTitle} · ${o.packageName} · '
                    '${timeAgo(o.createdAt)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: ClicksoneColors.mutedText,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              o.formattedPrice,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(width: 12),
            StatusMenu(
              order: order,
              onChanged: (status) => onSetStatus(order, status),
            ),
            IconButton(
              tooltip: 'Open chat',
              onPressed: chat == null ? null : () => onOpenChat(chat),
              icon: const Icon(Icons.chat_bubble_outline, size: 20),
              color: ClicksoneColors.purple,
            ),
          ],
        ),
      ),
    );
  }
}
