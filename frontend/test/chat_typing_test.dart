import 'dart:async';

import 'package:clicksone_app/core/theme/app_themes.dart';
import 'package:clicksone_app/features/messages/data/messages_repository.dart';
import 'package:clicksone_app/features/messages/data/typing_status.dart';
import 'package:clicksone_app/features/messages/models/conversation.dart';
import 'package:clicksone_app/features/messages/screens/conversation_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// A Firestore-like chat whose "team typing" time the test controls.
class _TypingChat implements MessagesRepository, TypingStatus {
  final team = StreamController<DateTime?>.broadcast();
  int customerSignals = 0;

  @override
  Stream<DateTime?> teamTypingAt(String conversationId) => team.stream;

  @override
  Future<void> markTyping(String conversationId) async => customerSignals++;

  @override
  Future<List<Conversation>> list({String search = ''}) async => const [];

  @override
  Future<ConversationDetail> detail(String id) async =>
      const ConversationDetail(id: 'c1', name: 'Clicks Team', messages: []);

  @override
  Future<Message> send(String id, String body) => throw UnimplementedError();

  @override
  Stream<void> get changes => const Stream.empty();

  @override
  Stream<void> conversationChanges(String id) => const Stream.empty();

  @override
  String? get userId => 'me';
}

void main() {
  testWidgets('Team typing shows three dots, then they go away', (
    tester,
  ) async {
    final chat = _TypingChat();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppThemes.light,
        home: ConversationDetailScreen(
          conversation: const Conversation(
            id: 'c1',
            name: 'Clicks Team',
            preview: '',
            timestamp: '',
            unreadCount: 0,
            avatarLabel: 'C',
            isDemo: false,
            kind: 'team',
          ),
          repository: chat,
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('chat-typing')), findsNothing);
    expect(find.text('Online'), findsOneWidget);

    chat.team.add(DateTime.now());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('chat-typing')), findsOneWidget);
    expect(find.text('Typing...'), findsOneWidget);

    // No new signal for a while: the dots disappear by themselves.
    await tester.runAsync(() => Future<void>.delayed(typingFreshFor));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('chat-typing')), findsNothing);
    expect(find.text('Online'), findsOneWidget);
  });

  testWidgets('Typing in the box tells the team, at most every 3 seconds', (
    tester,
  ) async {
    final chat = _TypingChat();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppThemes.light,
        home: ConversationDetailScreen(
          conversation: const Conversation(
            id: 'c1',
            name: 'Clicks Team',
            preview: '',
            timestamp: '',
            unreadCount: 0,
            avatarLabel: 'C',
            isDemo: false,
            kind: 'team',
          ),
          repository: chat,
        ),
      ),
    );
    await tester.pump();
    final input = find.byKey(const ValueKey('chat-input'));
    await tester.enterText(input, 'H');
    await tester.enterText(input, 'He');
    await tester.enterText(input, 'Hel');
    expect(chat.customerSignals, 1);
  });

  test('A typing signal counts for a few seconds only', () {
    final now = DateTime(2026, 12, 18, 12);
    expect(isTypingFresh(null, now), isFalse);
    expect(
      isTypingFresh(now.subtract(const Duration(seconds: 2)), now),
      isTrue,
    );
    expect(
      isTypingFresh(now.subtract(const Duration(seconds: 7)), now),
      isFalse,
    );
  });
}
