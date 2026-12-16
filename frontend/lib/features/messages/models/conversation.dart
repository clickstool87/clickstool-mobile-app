class Conversation {
  const Conversation({
    this.id,
    required this.name,
    required this.preview,
    required this.timestamp,
    required this.unreadCount,
    required this.avatarLabel,
    this.isDemo = true,
    this.kind = 'direct',
  });

  /// "team" is the customer's single Clicks Team thread (orange "C" avatar).
  final String kind;

  bool get isTeam => kind == 'team';

  final String name;

  /// Backend id: the FastAPI number as text, or the Firestore document id.
  final String? id;
  final String preview;
  final String timestamp;
  final int unreadCount;
  final String avatarLabel;
  final bool isDemo;

  factory Conversation.fromJson(Map<String, dynamic> json) => Conversation(
    id: json['id'] == null ? null : '${json['id']}',
    name: json['name'] as String,
    preview: json['preview'] as String,
    timestamp: _displayTime(json['updated_at'] as String?),
    unreadCount: json['unread_count'] as int? ?? 0,
    avatarLabel: (json['avatar_label'] as String?)?.isNotEmpty == true
        ? json['avatar_label'] as String
        : (json['name'] as String).substring(0, 1).toUpperCase(),
    isDemo: false,
    kind: json['kind'] as String? ?? 'direct',
  );
}

class Message {
  const Message({
    required this.id,
    required this.body,
    required this.senderId,
    required this.createdAt,
    this.senderName = '',
    this.source = 'user',
  });

  final String id;
  final String body;
  final String senderId;
  final DateTime createdAt;
  final String senderName;

  /// "user" for people, "assistant" for the automated Clicksone Assistant.
  final String source;

  bool get isAssistant => source == 'assistant';

  factory Message.fromJson(Map<String, dynamic> json) => Message(
    id: '${json['id']}',
    body: json['body'] as String,
    senderId: '${json['sender_id']}',
    createdAt: parseApiTime(json['created_at'] as String),
    senderName: json['sender_name'] as String? ?? '',
    source: json['source'] as String? ?? 'user',
  );
}

class ConversationDetail {
  const ConversationDetail({
    required this.id,
    required this.name,
    required this.messages,
  });

  final String id;
  final String name;
  final List<Message> messages;

  factory ConversationDetail.fromJson(Map<String, dynamic> json) =>
      ConversationDetail(
        id: '${json['id']}',
        name: json['name'] as String,
        messages: (json['messages'] as List<dynamic>)
            .map((item) => Message.fromJson(item as Map<String, dynamic>))
            .toList(),
      );
}

String _displayTime(String? value) {
  if (value == null) return '';
  if (DateTime.tryParse(value) == null) return value;
  return displayTime(parseApiTime(value));
}

/// "3:05 PM" for a message or conversation time.
String displayTime(DateTime date) {
  final hour = date.hour == 0
      ? 12
      : (date.hour > 12 ? date.hour - 12 : date.hour);
  final minute = date.minute.toString().padLeft(2, '0');
  return '$hour:$minute ${date.hour >= 12 ? 'PM' : 'AM'}';
}

const demoConversations = [
  Conversation(
    name: 'Clicks Team',
    preview: 'Your latest project update is ready to review.',
    timestamp: '10:42 AM',
    unreadCount: 3,
    avatarLabel: 'C',
    kind: 'team',
  ),
];

/// API times are UTC. The API may leave out the "Z" (SQLite drops it), so a
/// time without a zone is read as UTC, then shown in the phone's time.
DateTime parseApiTime(String value) {
  final hasZone = RegExp(r'(Z|[+-]\d\d:?\d\d)$').hasMatch(value.trim());
  return DateTime.parse(hasZone ? value : '${value.trim()}Z').toLocal();
}
