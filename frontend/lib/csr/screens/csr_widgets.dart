import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../data/csr_models.dart';

/// A white rounded panel.
class Panel extends StatelessWidget {
  const Panel({
    required this.child,
    this.padding = const EdgeInsets.all(18),
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: Color(0xFFEDE8F8)),
    ),
    clipBehavior: Clip.antiAlias,
    child: Padding(padding: padding, child: child),
  );
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});

  final OrderStatus status;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: status.color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      status.label,
      style: TextStyle(
        color: status.color,
        fontSize: 12,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

/// The order's status, as a menu the CSR can change it from.
class StatusMenu extends StatelessWidget {
  const StatusMenu({required this.order, required this.onChanged, super.key});

  final CsrOrder order;
  final ValueChanged<OrderStatus> onChanged;

  @override
  Widget build(BuildContext context) => PopupMenuButton<OrderStatus>(
    key: ValueKey('status-${order.id}'),
    tooltip: 'Change status',
    onSelected: (status) {
      if (status != order.order.status) onChanged(status);
    },
    itemBuilder: (context) => [
      for (final status in OrderStatus.values)
        PopupMenuItem(
          value: status,
          child: Row(
            children: [
              Icon(Icons.circle, size: 10, color: status.color),
              const SizedBox(width: 10),
              Text(status.label),
              if (status == order.order.status) ...[
                const Spacer(),
                const Icon(Icons.check, size: 18),
              ],
            ],
          ),
        ),
    ],
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        StatusChip(order.order.status),
        const Icon(
          Icons.expand_more,
          size: 18,
          color: ClicksoneColors.mutedText,
        ),
      ],
    ),
  );
}

class Avatar extends StatelessWidget {
  const Avatar(this.client, {this.size = 40, super.key});

  final CsrClient client;
  final double size;

  static const _colors = [
    Color(0xFF6732FF),
    Color(0xFFFF8A2B),
    Color(0xFF2F9BFF),
    Color(0xFF37B980),
    Color(0xFFE0457B),
  ];

  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: size / 2,
    backgroundColor: _colors[client.uid.hashCode.abs() % _colors.length],
    child: Text(
      client.initials,
      style: TextStyle(
        color: Colors.white,
        fontSize: size * 0.36,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {this.trailing, super.key});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      children: [
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

class EmptyNote extends StatelessWidget {
  const EmptyNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 28),
    child: Center(
      child: Text(
        text,
        style: const TextStyle(color: ClicksoneColors.mutedText),
      ),
    ),
  );
}
