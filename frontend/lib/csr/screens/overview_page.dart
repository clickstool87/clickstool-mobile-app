import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../data/csr_models.dart';
import 'csr_shell.dart';
import 'csr_widgets.dart';

class OverviewPage extends StatelessWidget {
  const OverviewPage({
    required this.data,
    required this.member,
    required this.onOpenChat,
    required this.onOpenOrders,
    super.key,
  });

  final CsrData data;
  final CsrMember member;
  final ValueChanged<String> onOpenChat;
  final VoidCallback onOpenOrders;

  @override
  Widget build(BuildContext context) {
    int count(OrderStatus status) =>
        data.orders.where((order) => order.order.status == status).length;
    final waiting = data.conversations
        .where((chat) => chat.unreadForTeam > 0)
        .take(5)
        .toList();
    final width = MediaQuery.sizeOf(context).width;
    final columns = width >= 760 ? 3 : 1;

    return ListView(
      padding: EdgeInsets.symmetric(
        horizontal: width >= 760 ? 40 : 20,
        vertical: 32,
      ),
      children: [
        Text(
          'Hello, ${member.name.split(' ').first}',
          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        const Text(
          "Here's what needs you today.",
          style: TextStyle(color: ClicksoneColors.mutedText, fontSize: 15),
        ),
        const SizedBox(height: 28),
        GridView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: 16,
            crossAxisSpacing: 16,
            mainAxisExtent: 104,
          ),
          children: [
            StatCard(
              label: 'Chats to answer',
              value: '${data.unreadChats}',
              icon: Icons.mark_chat_unread_outlined,
              color: const Color(0xFFE0457B),
            ),
            StatCard(
              label: 'New orders',
              value: '${count(OrderStatus.pending)}',
              icon: Icons.fiber_new_outlined,
              color: OrderStatus.pending.color,
            ),
            StatCard(
              label: 'In progress',
              value: '${count(OrderStatus.inProgress)}',
              icon: Icons.autorenew,
              color: OrderStatus.inProgress.color,
            ),
          ],
        ),
        const SizedBox(height: 32),
        SectionTitle(
          'Waiting for a reply',
          trailing: TextButton(
            onPressed: onOpenOrders,
            child: const Text('See orders'),
          ),
        ),
        Panel(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              if (waiting.isEmpty)
                const EmptyNote('All caught up. No chats are waiting.'),
              for (final (i, chat) in waiting.indexed) ...[
                if (i > 0)
                  const Divider(
                    height: 1,
                    indent: 72,
                    color: Color(0xFFF0ECF8),
                  ),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 4,
                  ),
                  leading: Avatar(data.client(chat.userId)),
                  title: Text(
                    data.chatLabel(chat),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    chat.lastMessage,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Text(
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
