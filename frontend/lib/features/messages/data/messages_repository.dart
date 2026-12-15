import 'dart:convert';

import '../../../core/api/api_client.dart';
import '../models/conversation.dart';

class MessagesRepository {
  const MessagesRepository(this.api, this.token);

  final ApiClient api;
  final String token;

  Future<List<Conversation>> list({String search = ''}) =>
      api.fetchConversations(token, search: search);
  Future<ConversationDetail> detail(int id) => api.fetchConversation(token, id);
  Future<Message> send(int id, String body) => api.sendMessage(token, id, body);

  /// The signed-in user's id, read from the token's `sub`, so the chat can
  /// put your own messages on the right. Null if the token can't be read.
  int? get userId => userIdFromToken(token);
}

int? userIdFromToken(String token) {
  final parts = token.split('.');
  if (parts.length != 3) return null;
  try {
    final payload = utf8.decode(
      base64Url.decode(base64Url.normalize(parts[1])),
    );
    final sub = (jsonDecode(payload) as Map<String, dynamic>)['sub'];
    return int.tryParse('$sub');
  } on FormatException {
    return null;
  }
}
