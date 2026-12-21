import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../data/csr_models.dart';
import 'csr_shell.dart';
import 'csr_widgets.dart';
import 'orders_page.dart';

/// Every client, with their projects (orders) and chats.
class ClientsPage extends StatefulWidget {
  const ClientsPage({
    required this.data,
    required this.selected,
    required this.onSelect,
    required this.onSetStatus,
    required this.onOpenChat,
    super.key,
  });

  final CsrData data;
  final String? selected;
  final ValueChanged<String?> onSelect;
  final void Function(CsrOrder order, OrderStatus status) onSetStatus;
  final ValueChanged<String> onOpenChat;

  @override
  State<ClientsPage> createState() => _ClientsPageState();
}

class _ClientsPageState extends State<ClientsPage> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final query = _search.trim().toLowerCase();
    final clients = [
      for (final client in data.allClients)
        if (query.isEmpty ||
            '${client.name} ${client.email}'.toLowerCase().contains(query))
          client,
    ];
    final wide = MediaQuery.sizeOf(context).width >= 900;
    CsrClient? open;
    for (final client in data.allClients) {
      if (client.uid == widget.selected) open = client;
    }

    final list = ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          key: const ValueKey('clients-search'),
          onChanged: (text) => setState(() => _search = text),
          decoration: const InputDecoration(
            hintText: 'Search clients',
            prefixIcon: Icon(Icons.search),
            isDense: true,
          ),
        ),
        const SizedBox(height: 12),
        if (clients.isEmpty) const EmptyNote('No clients yet.'),
        for (final client in clients)
          _ClientTile(
            client: client,
            data: data,
            selected: client.uid == widget.selected,
            onTap: () => widget.onSelect(client.uid),
          ),
      ],
    );

    final detail = open == null
        ? const EmptyNote('Choose a client to see their projects.')
        : _ClientDetail(
            key: ValueKey(open.uid),
            client: open,
            data: data,
            onBack: wide ? null : () => widget.onSelect(null),
            onSetStatus: widget.onSetStatus,
            onOpenChat: widget.onOpenChat,
          );

    if (!wide) return open == null ? list : detail;
    return Row(
      children: [
        SizedBox(
          width: 340,
          child: ColoredBox(color: Colors.white, child: list),
        ),
        const VerticalDivider(width: 1, color: Color(0xFFEDE8F8)),
        Expanded(child: detail),
      ],
    );
  }
}

class _ClientTile extends StatelessWidget {
  const _ClientTile({
    required this.client,
    required this.data,
    required this.selected,
    required this.onTap,
  });

  final CsrClient client;
  final CsrData data;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final orders = data.orders.where((o) => o.userId == client.uid).length;
    return Material(
      color: selected ? ClicksoneColors.purpleSoft : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: ListTile(
        key: ValueKey('client-${client.uid}'),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        onTap: onTap,
        leading: Avatar(client),
        title: Text(
          client.name,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          client.email.isEmpty ? 'No profile saved yet' : client.email,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Text(
          '$orders ${orders == 1 ? 'order' : 'orders'}',
          style: const TextStyle(
            fontSize: 12,
            color: ClicksoneColors.mutedText,
          ),
        ),
      ),
    );
  }
}

class _ClientDetail extends StatelessWidget {
  const _ClientDetail({
    required this.client,
    required this.data,
    required this.onSetStatus,
    required this.onOpenChat,
    this.onBack,
    super.key,
  });

  final CsrClient client;
  final CsrData data;
  final VoidCallback? onBack;
  final void Function(CsrOrder order, OrderStatus status) onSetStatus;
  final ValueChanged<String> onOpenChat;

  @override
  Widget build(BuildContext context) {
    final orders = data.orders.where((o) => o.userId == client.uid).toList();
    final chats = data.conversations
        .where((c) => c.userId == client.uid)
        .toList();
    final wide = MediaQuery.sizeOf(context).width >= 760;
    return ListView(
      padding: EdgeInsets.symmetric(horizontal: wide ? 36 : 16, vertical: 24),
      children: [
        Row(
          children: [
            if (onBack != null)
              IconButton(
                tooltip: 'Back to clients',
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back),
              ),
            Avatar(client, size: 52),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    client.name,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (client.email.isNotEmpty)
                    SelectableText(
                      client.email,
                      style: const TextStyle(color: ClicksoneColors.mutedText),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 28),
        SectionTitle('Projects (${orders.length})'),
        Panel(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              if (orders.isEmpty) const EmptyNote('No orders yet.'),
              for (final (i, order) in orders.indexed) ...[
                if (i > 0) const Divider(height: 1, color: Color(0xFFF0ECF8)),
                OrderRow(
                  order: order,
                  label: data.orderLabel(order),
                  onSetStatus: onSetStatus,
                  onOpenChat: onOpenChat,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 28),
        SectionTitle('Chats (${chats.length})'),
        Panel(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              if (chats.isEmpty) const EmptyNote('No chats yet.'),
              for (final (i, chat) in chats.indexed) ...[
                if (i > 0) const Divider(height: 1, color: Color(0xFFF0ECF8)),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 18),
                  title: Text(
                    data.chatLabel(chat),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    chat.lastMessage,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: chat.unreadForTeam > 0
                      ? Badge(label: Text('${chat.unreadForTeam}'))
                      : Text(
                          timeAgo(chat.lastMessageAt),
                          style: const TextStyle(
                            color: ClicksoneColors.mutedText,
                            fontSize: 12,
                          ),
                        ),
                  onTap: () => onOpenChat(chat.id),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
