class Conversation {
  const Conversation({
    required this.name,
    required this.preview,
    required this.timestamp,
    required this.unreadCount,
    required this.avatarLabel,
    this.isDemo = true,
  });

  final String name;
  final String preview;
  final String timestamp;
  final int unreadCount;
  final String avatarLabel;
  final bool isDemo;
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
