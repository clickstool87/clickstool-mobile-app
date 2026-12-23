import '../../features/messages/models/conversation.dart'
    show MessageAttachment;
import '../../features/messages/data/message_reactions.dart';
import '../../features/orders/models/service_order.dart';

export '../../features/messages/models/conversation.dart'
    show MessageAttachment;

export '../../features/orders/models/service_order.dart'
    show OrderStatus, ServiceOrder, dateFrom, formatOrderDate;

/// A signed-in Clicksone team member (a CSR or an admin).
class CsrMember {
  const CsrMember({
    required this.uid,
    required this.email,
    required this.name,
    this.role = 'csr',
  });

  final String uid;
  final String email;
  final String name;

  /// `csr` or `admin`, from the member's `team/{uid}` document.
  final String role;
}

/// A customer of the app, from `users/{uid}`.
class CsrClient {
  const CsrClient({required this.uid, required this.name, this.email = ''});

  final String uid;
  final String name;
  final String email;

  /// Shown when the client has not saved a profile yet.
  factory CsrClient.unknown(String uid) => CsrClient(
    uid: uid,
    name: 'Client ${uid.length > 6 ? uid.substring(0, 6) : uid}',
  );

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    final first = parts.first.isEmpty ? '?' : parts.first[0];
    final second = parts.length > 1 && parts[1].isNotEmpty ? parts[1][0] : '';
    return (first + second).toUpperCase();
  }
}

/// An order with the client it belongs to.
class CsrOrder {
  const CsrOrder({required this.order, required this.userId});

  final ServiceOrder order;
  final String userId;

  String get id => order.id;
}

/// One client chat, from `conversations/{id}`.
class CsrConversation {
  const CsrConversation({
    required this.id,
    required this.userId,
    required this.title,
    required this.lastMessage,
    this.orderId = '',
    this.lastMessageAt,
    this.unreadForTeam = 0,
    this.lastFromTeam = false,
    this.customerTypingAt,
  });

  factory CsrConversation.fromMap(String id, Map<String, dynamic> data) =>
      CsrConversation(
        id: id,
        userId: data['userId'] as String? ?? '',
        title: data['title'] as String? ?? 'Chat',
        lastMessage: data['lastMessage'] as String? ?? '',
        orderId: data['orderId'] as String? ?? '',
        lastMessageAt: dateFrom(data['lastMessageAt']),
        unreadForTeam: (data['unreadForTeam'] as num?)?.toInt() ?? 0,
        lastFromTeam: data['lastSenderRole'] == 'team',
        customerTypingAt: dateFrom(data['customerTypingAt']),
      );

  final String id;
  final String userId;
  final String title;
  final String lastMessage;
  final String orderId;
  final DateTime? lastMessageAt;
  final int unreadForTeam;
  final bool lastFromTeam;
  final DateTime? customerTypingAt;

  /// The client typed in the last few seconds.
  bool get clientTyping {
    final at = customerTypingAt;
    return at != null && DateTime.now().difference(at).inSeconds < 6;
  }
}

/// One chat message.
class CsrMessage {
  const CsrMessage({
    required this.id,
    required this.text,
    required this.fromTeam,
    required this.at,
    this.attachment,
    this.reactions = const {},
  });

  factory CsrMessage.fromMap(String id, Map<String, dynamic> data) =>
      CsrMessage(
        id: id,
        text: data['text'] as String? ?? '',
        fromTeam: data['senderRole'] == 'team',
        at: dateFrom(data['createdAt']) ?? DateTime.now(),
        attachment: MessageAttachment.fromMap(data['attachment']),
        reactions: reactionsFrom(data['reactions']),
      );

  final String id;
  final String text;
  final bool fromTeam;
  final DateTime at;

  /// A photo or file sent in this message.
  final MessageAttachment? attachment;

  /// Emoji reactions by user id: the client's and each team member's.
  final Map<String, String> reactions;

  /// The text to show: none when it only names the attachment.
  String get visibleText =>
      attachment != null && text == attachment!.fallbackText ? '' : text;
}

/// "Just now", "5 min", "3 h", "2 d" or the date.
String timeAgo(DateTime? at, {DateTime? now}) {
  if (at == null) return '';
  final gap = (now ?? DateTime.now()).difference(at);
  if (gap.inMinutes < 1) return 'Just now';
  if (gap.inHours < 1) return '${gap.inMinutes} min';
  if (gap.inDays < 1) return '${gap.inHours} h';
  if (gap.inDays < 7) return '${gap.inDays} d';
  return formatOrderDate(at).split(',').first;
}

/// Someone on the dashboard's Team page: a CSR or admin, or an email an
/// admin added who has not signed in yet ([invited]).
class TeamEntry {
  const TeamEntry({
    required this.id,
    required this.email,
    required this.name,
    required this.role,
    required this.active,
    this.invited = false,
  });

  /// The person's UID, or the email for an invite.
  final String id;
  final String email;
  final String name;

  /// `csr` or `admin`.
  final String role;
  final bool active;

  /// Added by an admin, waiting for the person's first sign-in.
  final bool invited;

  bool get isAdmin => role == 'admin';
}
