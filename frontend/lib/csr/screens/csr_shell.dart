import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../data/csr_models.dart';
import '../data/csr_repository.dart';
import 'clients_page.dart';
import 'csr_widgets.dart';
import 'inbox_page.dart';
import 'orders_page.dart';
import 'overview_page.dart';
import 'team_page.dart';

/// Everything the pages share: live orders, chats and clients.
class CsrData {
  const CsrData({
    required this.orders,
    required this.conversations,
    required this.clients,
    required this.loaded,
  });

  final List<CsrOrder> orders;
  final List<CsrConversation> conversations;
  final Map<String, CsrClient> clients;
  final bool loaded;

  CsrClient client(String uid) => clients[uid] ?? CsrClient.unknown(uid);

  /// A chat's name in lists: the client, then the order number in curly
  /// braces, e.g. "Zainab Abbas {#A1B2C3}".
  String chatLabel(CsrConversation chat) {
    final name = client(chat.userId).name;
    final number =
        order(chat.orderId)?.order.number ??
        (chat.orderId.isEmpty
            ? null
            : '#${(chat.orderId.length > 6 ? chat.orderId.substring(chat.orderId.length - 6) : chat.orderId).toUpperCase()}');
    return number == null ? name : '$name {$number}';
  }

  /// An order's client with the order number, e.g. "Zainab {#A1B2C3}".
  String orderLabel(CsrOrder order) =>
      '${client(order.userId).name} {${order.order.number}}';

  int get unreadChats =>
      conversations.where((chat) => chat.unreadForTeam > 0).length;

  CsrOrder? order(String id) {
    for (final order in orders) {
      if (order.id == id) return order;
    }
    return null;
  }

  /// Everyone with a profile, an order or a chat.
  List<CsrClient> get allClients {
    final ids = {
      ...clients.keys,
      for (final order in orders) order.userId,
      for (final chat in conversations) chat.userId,
    }..remove('');
    final list = [for (final id in ids) client(id)]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  }
}

enum CsrPage {
  overview('Overview', Icons.dashboard_outlined, Icons.dashboard),
  inbox('Inbox', Icons.chat_bubble_outline, Icons.chat_bubble),
  orders('Orders', Icons.receipt_long_outlined, Icons.receipt_long),
  clients('Clients', Icons.people_outline, Icons.people),
  team('Team', Icons.admin_panel_settings_outlined, Icons.admin_panel_settings);

  const CsrPage(this.label, this.icon, this.selectedIcon);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

class CsrShell extends StatefulWidget {
  const CsrShell({
    required this.member,
    required this.repository,
    required this.onSignOut,
    super.key,
  });

  final CsrMember member;
  final CsrRepository repository;
  final Future<void> Function() onSignOut;

  @override
  State<CsrShell> createState() => _CsrShellState();
}

class _CsrShellState extends State<CsrShell> {
  CsrPage _page = CsrPage.overview;
  String? _openChat;
  String? _openClient;

  List<CsrOrder> _orders = const [];
  List<CsrConversation> _conversations = const [];
  Map<String, CsrClient> _clients = const {};
  final _loaded = <String>{};
  String? _error;
  final _subscriptions = <StreamSubscription<Object?>>[];

  @override
  void initState() {
    super.initState();
    final repository = widget.repository;
    void failed(Object error) {
      if (mounted) {
        setState(
          () => _error =
              'Could not load live data. Check that this account has CSR '
              'access and the internet is on.',
        );
      }
    }

    _subscriptions
      ..add(
        repository.orders().listen(
          (orders) => setState(() {
            _orders = orders;
            _loaded.add('orders');
          }),
          onError: failed,
        ),
      )
      ..add(
        repository.conversations().listen(
          (list) => setState(() {
            _conversations = list;
            _loaded.add('chats');
          }),
          onError: failed,
        ),
      )
      ..add(
        repository.clients().listen(
          (clients) => setState(() => _clients = clients),
          onError: (_) {},
        ),
      );
  }

  @override
  void dispose() {
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    super.dispose();
  }

  CsrData get _data => CsrData(
    orders: _orders,
    conversations: _conversations,
    clients: _clients,
    loaded: _loaded.length >= 2,
  );

  void _go(CsrPage page, {String? chat, String? client}) => setState(() {
    _page = page;
    _openChat = chat ?? _openChat;
    _openClient = client ?? _openClient;
  });

  Future<void> _setStatus(CsrOrder order, OrderStatus status) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.repository.setStatus(order, status);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${order.order.number} is now ${status.label}. '
            'The client has been notified.',
          ),
        ),
      );
    } on Exception {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not change the status.')),
      );
    }
  }

  Widget _content(CsrData data) => switch (_page) {
    CsrPage.overview => OverviewPage(
      data: data,
      member: widget.member,
      onOpenChat: (id) => _go(CsrPage.inbox, chat: id),
      onOpenOrders: () => _go(CsrPage.orders),
    ),
    CsrPage.inbox => InboxPage(
      data: data,
      repository: widget.repository,
      selected: _openChat,
      onSelect: (id) => setState(() => _openChat = id),
      onSetStatus: _setStatus,
    ),
    CsrPage.orders => OrdersPage(
      data: data,
      onSetStatus: _setStatus,
      onOpenChat: (id) => _go(CsrPage.inbox, chat: id),
      onOpenClient: (uid) => _go(CsrPage.clients, client: uid),
    ),
    CsrPage.team => TeamPage(
      repository: widget.repository,
      member: widget.member,
    ),
    CsrPage.clients => ClientsPage(
      data: data,
      selected: _openClient,
      onSelect: (uid) => setState(() => _openClient = uid),
      onSetStatus: _setStatus,
      onOpenChat: (id) => _go(CsrPage.inbox, chat: id),
    ),
  };

  /// Everyone sees Team: admins manage it, CSRs see who is active.
  List<CsrPage> get _pages => CsrPage.values;

  Widget _badge(CsrPage page, Widget icon) {
    final unread = _data.unreadChats;
    if (page != CsrPage.inbox || unread == 0) return icon;
    return Badge(label: Text('$unread'), child: icon);
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final body = Column(
      children: [
        _TopBar(
          member: widget.member,
          demo: widget.repository.isDemo,
          title: _page.label,
          onSignOut: widget.onSignOut,
        ),
        if (_error != null)
          MaterialBanner(
            content: Text(_error!),
            actions: [
              TextButton(
                onPressed: () => setState(() => _error = null),
                child: const Text('Dismiss'),
              ),
            ],
          ),
        Expanded(
          child: !data.loaded && _error == null
              ? const Center(child: CircularProgressIndicator())
              : AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  switchInCurve: Curves.easeOutCubic,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween(
                        begin: const Offset(0, 0.02),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                  child: KeyedSubtree(
                    key: ValueKey(_page),
                    child: _content(data),
                  ),
                ),
        ),
      ],
    );
    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              extended: MediaQuery.sizeOf(context).width >= 1200,
              backgroundColor: ClicksoneColors.background,
              indicatorColor: ClicksoneColors.purple,
              selectedIndex: _pages.indexOf(_page),
              onDestinationSelected: (i) => _go(_pages[i]),
              unselectedIconTheme: const IconThemeData(color: Colors.white70),
              selectedIconTheme: const IconThemeData(color: Colors.white),
              unselectedLabelTextStyle: const TextStyle(color: Colors.white70),
              selectedLabelTextStyle: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
              labelType: MediaQuery.sizeOf(context).width >= 1200
                  ? NavigationRailLabelType.none
                  : NavigationRailLabelType.all,
              leading: Padding(
                padding: const EdgeInsets.symmetric(vertical: 18),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.asset(
                    'assets/brand/clicksone-emblem.png',
                    width: 40,
                    height: 40,
                  ),
                ),
              ),
              destinations: [
                for (final page in _pages)
                  NavigationRailDestination(
                    icon: _badge(page, Icon(page.icon)),
                    selectedIcon: _badge(page, Icon(page.selectedIcon)),
                    label: Text(page.label),
                  ),
              ],
            ),
            Expanded(child: body),
          ],
        ),
      );
    }
    return Scaffold(
      body: SafeArea(bottom: false, child: body),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _pages.indexOf(_page),
        onDestinationSelected: (i) => _go(_pages[i]),
        destinations: [
          for (final page in _pages)
            NavigationDestination(
              icon: _badge(page, Icon(page.icon)),
              selectedIcon: _badge(page, Icon(page.selectedIcon)),
              label: page.label,
            ),
        ],
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.member,
    required this.demo,
    required this.title,
    required this.onSignOut,
  });

  final CsrMember member;
  final bool demo;
  final String title;
  final Future<void> Function() onSignOut;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(24, 14, 16, 14),
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(bottom: BorderSide(color: Color(0xFFEDE8F8))),
    ),
    child: Row(
      children: [
        Flexible(
          child: Text(
            title,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
        ),
        if (demo) ...[
          const SizedBox(width: 12),
          Container(
            key: const ValueKey('csr-demo-label'),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF4E0),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              'DEMO DATA',
              style: TextStyle(
                color: Color(0xFF8A5A00),
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.5,
              ),
            ),
          ),
        ],
        const Spacer(),
        Tooltip(
          message: member.email,
          child: Avatar(
            CsrClient(uid: member.uid, name: member.name),
            size: 32,
          ),
        ),
        if (MediaQuery.sizeOf(context).width >= 600) ...[
          const SizedBox(width: 10),
          Flexible(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  member.name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  member.role == 'admin' ? 'Admin' : 'Customer support',
                  style: const TextStyle(
                    color: ClicksoneColors.mutedText,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(width: 6),
        IconButton(
          key: const ValueKey('csr-sign-out'),
          tooltip: 'Sign out',
          onPressed: onSignOut,
          icon: const Icon(Icons.logout),
        ),
      ],
    ),
  );
}

/// A stat on the Overview.
class StatCard extends StatelessWidget {
  const StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    super.key,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Panel(
    child: Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: ClicksoneColors.mutedText),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
