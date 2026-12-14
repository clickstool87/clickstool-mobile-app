class Conversation {
  const Conversation({
    this.id,
    required this.name,
    required this.preview,
    required this.timestamp,
    required this.unreadCount,
    required this.avatarLabel,
    this.isDemo = true,
  });

  final String name;
  final int? id;
  final String preview;
  final String timestamp;
  final int unreadCount;
  final String avatarLabel;
  final bool isDemo;

  factory Conversation.fromJson(Map<String, dynamic> json) => Conversation(
    id: json['id'] as int?,
    name: json['name'] as String,
    preview: json['preview'] as String,
    timestamp: _displayTime(json['updated_at'] as String?),
    unreadCount: json['unread_count'] as int? ?? 0,
    avatarLabel: (json['name'] as String).substring(0, 1).toUpperCase(),
    isDemo: false,
  );
}

class Message {
  const Message({
    required this.id,
    required this.body,
    required this.senderId,
    required this.createdAt,
  });

  final int id;
  final String body;
  final int senderId;
  final DateTime createdAt;

  factory Message.fromJson(Map<String, dynamic> json) => Message(
    id: json['id'] as int,
    body: json['body'] as String,
    senderId: json['sender_id'] as int,
    createdAt: DateTime.parse(json['created_at'] as String),
  );
}

class ConversationDetail {
  const ConversationDetail({
    required this.id,
    required this.name,
    required this.messages,
  });

  final int id;
  final String name;
  final List<Message> messages;

  factory ConversationDetail.fromJson(Map<String, dynamic> json) =>
      ConversationDetail(
        id: json['id'] as int,
        name: json['name'] as String,
        messages: (json['messages'] as List<dynamic>)
            .map((item) => Message.fromJson(item as Map<String, dynamic>))
            .toList(),
      );
}

String _displayTime(String? value) {
  if (value == null) return '';
  final date = DateTime.tryParse(value)?.toLocal();
  if (date == null) return value;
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
  ),
];
