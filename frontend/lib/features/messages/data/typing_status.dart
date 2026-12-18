/// "Typing..." for a chat. Only chats stored in Firestore support it; the
/// chat screen checks `repository is TypingStatus` before using it.
abstract interface class TypingStatus {
  /// When the Clicksone team last typed in chat [conversationId], or null.
  /// The team (or its admin tool) writes `teamTypingAt` on the conversation.
  Stream<DateTime?> teamTypingAt(String conversationId);

  /// Tells the team the customer is typing (`customerTypingAt`). Fails
  /// silently: typing status must never get in the way of the chat.
  Future<void> markTyping(String conversationId);
}

/// How long a typing signal counts after it was sent.
const typingFreshFor = Duration(seconds: 6);

/// True while [at] is recent enough to show "typing". Allows a little clock
/// difference between the phone and the server.
bool isTypingFresh(DateTime? at, DateTime now) {
  if (at == null) return false;
  final age = now.difference(at);
  return age < typingFreshFor && age > const Duration(seconds: -30);
}
