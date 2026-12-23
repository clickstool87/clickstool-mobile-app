import 'dart:async';
import 'dart:typed_data';

import 'csr_models.dart';
import 'csr_repository.dart';

/// Labelled sample data, for trying the dashboard before Firebase is set up
/// and for tests. Changes stay in memory.
class DemoCsrRepository implements CsrRepository {
  DemoCsrRepository({DateTime? now}) : _now = now ?? DateTime.now() {
    _seed();
  }

  final DateTime _now;
  final _orders = <CsrOrder>[];
  final _conversations = <CsrConversation>[];
  final _messages = <String, List<CsrMessage>>{};
  final _clients = <String, CsrClient>{};
  final _files = <String, Uint8List>{};
  final _team = <TeamEntry>[
    const TeamEntry(
      id: 'demo-csr',
      email: 'csr@demo',
      name: 'Demo CSR',
      role: 'admin',
      active: true,
    ),
    const TeamEntry(
      id: 'demo-hina',
      email: 'hina@example.com',
      name: 'Hina Raza',
      role: 'csr',
      active: true,
    ),
  ];
  final _changed = StreamController<void>.broadcast();

  /// Typing stamps sent, for tests.
  final typingSent = <String>[];

  @override
  bool get isDemo => true;

  Stream<T> _watch<T>(T Function() read) async* {
    yield read();
    yield* _changed.stream.map((_) => read());
  }

  @override
  Stream<List<CsrOrder>> orders() => _watch(() => List.of(_orders));

  @override
  Stream<List<CsrConversation>> conversations() => _watch(() {
    final list = List.of(_conversations)
      ..sort(
        (a, b) => (b.lastMessageAt ?? _now).compareTo(a.lastMessageAt ?? _now),
      );
    return list;
  });

  @override
  Stream<List<CsrMessage>> messages(String conversationId) =>
      _watch(() => List.of(_messages[conversationId] ?? const <CsrMessage>[]));

  @override
  Stream<Map<String, CsrClient>> clients() => _watch(() => Map.of(_clients));

  @override
  Future<void> setStatus(CsrOrder order, OrderStatus status) async {
    final index = _orders.indexWhere((item) => item.id == order.id);
    if (index < 0) return;
    _orders[index] = CsrOrder(
      order: order.order.copyWith(status: status),
      userId: order.userId,
    );
    _changed.add(null);
  }

  @override
  Future<void> sendAttachment(
    CsrConversation conversation, {
    required String name,
    required String mime,
    required Uint8List bytes,
    required bool isImage,
  }) async {
    final id = 'demo-file-${_files.length}';
    _files[id] = bytes;
    final attachment = MessageAttachment(
      id: id,
      name: name,
      mime: mime,
      size: bytes.length,
      parts: 1,
      isImage: isImage,
    );
    await reply(
      conversation,
      attachment.fallbackText,
      attachment: attachment,
      preview: isImage ? 'Sent a photo' : 'Sent a file: $name',
    );
  }

  @override
  String get memberId => 'demo-csr';

  @override
  Future<void> react(
    String conversationId,
    String messageId,
    String? emoji,
  ) async {
    final list = _messages[conversationId];
    if (list == null) return;
    final i = list.indexWhere((m) => m.id == messageId);
    if (i < 0) return;
    final old = list[i];
    final reactions = {...old.reactions};
    if (emoji == null) {
      reactions.remove(memberId);
    } else {
      reactions[memberId] = emoji;
    }
    list[i] = CsrMessage(
      id: old.id,
      text: old.text,
      fromTeam: old.fromTeam,
      at: old.at,
      attachment: old.attachment,
      reactions: reactions,
    );
    _changed.add(null);
  }

  @override
  Future<Uint8List> attachmentBytes(
    String conversationId,
    MessageAttachment attachment,
  ) async => _files[attachment.id] ?? (throw StateError('No such file'));

  @override
  Future<void> reply(
    CsrConversation conversation,
    String text, {
    MessageAttachment? attachment,
    String? preview,
  }) async {
    final body = text.trim();
    if (body.isEmpty) return;
    final list = _messages.putIfAbsent(conversation.id, () => []);
    final now = DateTime.now();
    list.add(
      CsrMessage(
        id: 'm${list.length}',
        text: body,
        fromTeam: true,
        at: now,
        attachment: attachment,
      ),
    );
    _replace(
      conversation.id,
      (old) => CsrConversation(
        id: old.id,
        userId: old.userId,
        title: old.title,
        orderId: old.orderId,
        lastMessage: preview ?? body,
        lastMessageAt: now,
        lastFromTeam: true,
      ),
    );
  }

  @override
  Future<void> markRead(String conversationId) async {
    _replace(
      conversationId,
      (old) => CsrConversation(
        id: old.id,
        userId: old.userId,
        title: old.title,
        orderId: old.orderId,
        lastMessage: old.lastMessage,
        lastMessageAt: old.lastMessageAt,
        lastFromTeam: old.lastFromTeam,
      ),
    );
  }

  @override
  Future<void> typing(String conversationId) async =>
      typingSent.add(conversationId);

  @override
  Stream<List<TeamEntry>> team({bool activeOnly = false}) => _watch(
    () => [
      for (final entry in _team)
        if (!activeOnly || (entry.active && !entry.invited)) entry,
    ],
  );

  /// Invite emails sent, for tests.
  final invitesSent = <String>[];

  @override
  Future<InviteEmail> sendInviteEmail(String email) async {
    invitesSent.add(email);
    return InviteEmail.sent;
  }

  @override
  Future<bool> addTeamMember({
    required String email,
    required String name,
    required String role,
  }) async {
    final address = email.trim().toLowerCase();
    _team.removeWhere((entry) => entry.email == address);
    _team.add(
      TeamEntry(
        id: address,
        email: address,
        name: name.trim().isEmpty ? address.split('@').first : name.trim(),
        role: role,
        active: true,
        invited: true,
      ),
    );
    _changed.add(null);
    return true;
  }

  @override
  Future<void> setTeamActive(TeamEntry entry, bool active) async {
    final index = _team.indexWhere((item) => item.id == entry.id);
    if (index < 0) return;
    _team[index] = TeamEntry(
      id: entry.id,
      email: entry.email,
      name: entry.name,
      role: entry.role,
      active: active,
      invited: entry.invited,
    );
    _changed.add(null);
  }

  @override
  Future<void> removeTeamMember(TeamEntry entry) async {
    _team.removeWhere((item) => item.id == entry.id);
    _changed.add(null);
  }

  void _replace(String id, CsrConversation Function(CsrConversation) change) {
    final index = _conversations.indexWhere((item) => item.id == id);
    if (index < 0) return;
    _conversations[index] = change(_conversations[index]);
    _changed.add(null);
  }

  void _seed() {
    const people = [
      ('demo-ayesha', 'Ayesha Khan', 'ayesha.khan@example.com'),
      ('demo-bilal', 'Bilal Ahmed', 'bilal.ahmed@example.com'),
      ('demo-sara', 'Sara Malik', 'sara.malik@example.com'),
    ];
    for (final (uid, name, email) in people) {
      _clients[uid] = CsrClient(uid: uid, name: name, email: email);
    }
    const plan = [
      (
        'o1',
        'demo-ayesha',
        'branding',
        'Branding & Brand Identity',
        'Icon',
        'Business',
        180,
        OrderStatus.inProgress,
        30,
      ),
      (
        'o2',
        'demo-ayesha',
        'ui-ux',
        'UI/UX Design',
        'Nexa',
        'Standard',
        280,
        OrderStatus.pending,
        5,
      ),
      (
        'o3',
        'demo-bilal',
        'web',
        'Web Development',
        'Aksel',
        'Premium',
        900,
        OrderStatus.delivered,
        300,
      ),
      (
        'o4',
        'demo-sara',
        'social',
        'Social Media Marketing',
        'Lyra',
        'Basic',
        150,
        OrderStatus.pending,
        50,
      ),
      (
        'o5',
        'demo-bilal',
        'video',
        'Video Production',
        'Victor',
        'Standard',
        450,
        OrderStatus.completed,
        4000,
      ),
    ];
    for (final (
          id,
          uid,
          service,
          title,
          specialist,
          package,
          price,
          status,
          minutesAgo,
        )
        in plan) {
      _orders.add(
        CsrOrder(
          userId: uid,
          order: ServiceOrder(
            id: 'DEMO${id.toUpperCase()}',
            serviceId: service,
            serviceTitle: title,
            specialistName: specialist,
            packageId: package.toLowerCase(),
            packageName: package,
            packageDetails: '$package package',
            price: price,
            deliveryTime: '5-7 days',
            requirements: 'Demo order: details the client typed on Order Now.',
            status: status,
            createdAt: _now.subtract(Duration(minutes: minutesAgo)),
            conversationId: 'c$id',
            isDemo: true,
          ),
        ),
      );
    }
    const chats = [
      (
        'co1',
        'demo-ayesha',
        'Branding & Brand Identity',
        'o1',
        2,
        [
          (false, 'Hi! I need a logo for my clothing brand.'),
          (true, 'Great choice! Our designer has shared the first concepts.'),
          (false, 'Can we try a darker purple?'),
          (false, 'Also a version without the tagline please.'),
        ],
      ),
      (
        'co2',
        'demo-ayesha',
        'UI/UX Design',
        'o2',
        1,
        [(false, 'Hello, I just ordered the Standard package.')],
      ),
      (
        'co4',
        'demo-sara',
        'Social Media Marketing',
        'o4',
        0,
        [
          (false, 'When will the first posts be ready?'),
          (true, 'The first three posts will be with you on Friday.'),
        ],
      ),
    ];
    var minutes = 3;
    for (final (id, uid, title, orderId, unread, lines) in chats) {
      _messages[id] = [
        for (final (i, (team, text)) in lines.indexed)
          CsrMessage(
            id: '$id-$i',
            text: text,
            fromTeam: team,
            at: _now.subtract(Duration(minutes: minutes + 10 - i)),
          ),
      ];
      _conversations.add(
        CsrConversation(
          id: id,
          userId: uid,
          title: title,
          orderId: 'DEMO${orderId.toUpperCase()}',
          lastMessage: lines.last.$2,
          lastMessageAt: _now.subtract(Duration(minutes: minutes)),
          unreadForTeam: unread,
          lastFromTeam: lines.last.$1,
        ),
      );
      minutes += 40;
    }
  }
}
