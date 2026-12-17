import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/api/api_client.dart';
import '../../../core/firebase/cloud_user.dart';
import '../models/conversation.dart';
import 'firestore_messages_repository.dart';

/// The customer's chats. Firestore when the user is signed in to Firebase
/// (see docs/FIREBASE_BACKEND.md), otherwise the FastAPI backend.
abstract interface class MessagesRepository {
  /// Picks the backend for this session.
  static MessagesRepository forSession(ApiClient api, String token) {
    final uid = cloudUserId();
    if (uid != null) {
      return FirestoreMessagesRepository(FirebaseFirestore.instance, uid);
    }
    return ApiMessagesRepository(api, token);
  }

  /// The signed-in user's chat, set by the app shell; null when signed out
  /// or in the offline demo. Order screens use it to open the live chat.
  static MessagesRepository? current;

  Future<List<Conversation>> list({String search = ''});
  Future<ConversationDetail> detail(String id);
  Future<Message> send(String id, String body);

  /// Fires when any of the user's chats changes (a new order chat, a new
  /// last message), so the inbox can reload. Empty when not live.
  Stream<void> get changes;

  /// Fires when a message is added to chat [id], such as a team reply.
  Stream<void> conversationChanges(String id);

  /// The signed-in user's id, so the chat can put your own messages on the
  /// right. Null if it is not known.
  String? get userId;
}

class ApiMessagesRepository implements MessagesRepository {
  const ApiMessagesRepository(this.api, this.token);

  final ApiClient api;
  final String token;

  @override
  Future<List<Conversation>> list({String search = ''}) =>
      api.fetchConversations(token, search: search);

  @override
  Future<ConversationDetail> detail(String id) =>
      api.fetchConversation(token, int.parse(id));

  @override
  Future<Message> send(String id, String body) =>
      api.sendMessage(token, int.parse(id), body);

  @override
  Stream<void> get changes => const Stream.empty();

  @override
  Stream<void> conversationChanges(String id) => const Stream.empty();

  @override
  String? get userId => userIdFromToken(token);
}

/// The token's `sub` (the FastAPI user id), or null if it can't be read.
String? userIdFromToken(String token) {
  final parts = token.split('.');
  if (parts.length != 3) return null;
  try {
    final payload = utf8.decode(
      base64Url.decode(base64Url.normalize(parts[1])),
    );
    final sub = (jsonDecode(payload) as Map<String, dynamic>)['sub'];
    return sub == null ? null : '$sub';
  } on FormatException {
    return null;
  }
}
