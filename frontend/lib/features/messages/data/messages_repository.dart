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
}
