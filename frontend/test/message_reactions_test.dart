import 'package:clicksone_app/core/theme/app_themes.dart';
import 'package:clicksone_app/csr/data/csr_models.dart';
import 'package:clicksone_app/csr/data/csr_repository.dart';
import 'package:clicksone_app/features/messages/data/firestore_messages_repository.dart';
import 'package:clicksone_app/features/messages/data/message_reactions.dart';
import 'package:clicksone_app/features/messages/models/conversation.dart';
import 'package:clicksone_app/features/messages/screens/conversation_detail_screen.dart';
import 'package:clicksone_app/features/messages/widgets/message_reactions.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'csr_dashboard_test.dart' show openDemo;

const _demoChat = Conversation(
  name: 'Clicks Team',
  preview: '',
  timestamp: '',
  unreadCount: 0,
  avatarLabel: 'C',
);

void main() {
  test('Tapping the same reaction again removes it, another replaces it', () {
    expect(nextReaction(null, '👍'), '👍');
    expect(nextReaction('👍', '👍'), isNull);
    expect(nextReaction('👍', '✅'), '✅');
    expect(reactionsFrom({'u1': '👍', 'u2': 'not-allowed', 3: '✅'}), {
      'u1': '👍',
    });
  });

  test('Client and team each keep one reaction, seen on both sides', () async {
    final db = FakeFirebaseFirestore();
    final chat = db.collection('conversations').doc('c1');
    await chat.set({
      'userId': 'u1',
      'title': 'Logo design',
      'lastMessage': 'Hi',
      'lastMessageAt': Timestamp.now(),
      'unreadForTeam': 0,
      'unreadForUser': 0,
    });
    await chat.collection('messages').doc('m1').set({
      'senderId': 'u1',
      'senderRole': 'customer',
      'text': 'Here is the brief',
      'createdAt': Timestamp.now(),
    });
    final app = FirestoreMessagesRepository(db, 'u1');
    final csr = FirestoreCsrRepository(
      db,
      const CsrMember(uid: 'csr-1', email: 'csr@example.com', name: 'CSR'),
    );

    await app.react('c1', 'm1', '👍');
    await csr.react('c1', 'm1', '✅');
    // A second reaction from the same person replaces the first.
    await app.react('c1', 'm1', '😊');

    final seenByTeam = (await csr.messages('c1').first).single;
    expect(seenByTeam.reactions, {'u1': '😊', 'csr-1': '✅'});
    final seenByClient = (await app.detail('c1')).messages.single;
    expect(seenByClient.reactions, {'u1': '😊', 'csr-1': '✅'});

    await csr.react('c1', 'm1', null);
    expect((await app.detail('c1')).messages.single.reactions, {'u1': '😊'});
  });

  testWidgets('In the app, holding a message opens the emoji row', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppThemes.light,
        home: const ConversationDetailScreen(conversation: _demoChat),
      ),
    );
    await tester.pumpAndSettle();
    await tester.longPress(find.text('Great! The logo looks amazing!'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('reaction-menu')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('react-👍')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('reaction-menu')), findsNothing);
    expect(find.byType(ReactionChips), findsOneWidget);
    expect(find.text('👍'), findsOneWidget);

    // Another emoji replaces mine: still one reaction.
    await tester.longPress(find.text('Great! The logo looks amazing!'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('react-✅')));
    await tester.pumpAndSettle();
    expect(find.byType(ReactionChips), findsOneWidget);
    expect(find.text('✅'), findsOneWidget);
    expect(find.text('👍'), findsNothing);

    // The same one again removes it.
    await tester.longPress(find.text('Great! The logo looks amazing!'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('react-✅')));
    await tester.pumpAndSettle();
    expect(find.byType(ReactionChips), findsNothing);
  });

  testWidgets('In the dashboard, a CSR reacts with the react button', (
    tester,
  ) async {
    final repository = await openDemo(tester);
    await tester.tap(find.text('Inbox').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('chat-co1')));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('React').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('react-🙏')));
    await tester.pumpAndSettle();

    expect(find.byType(ReactionChips), findsOneWidget);
    final messages = await repository.messages('co1').first;
    expect(messages.first.reactions, {'demo-csr': '🙏'});
  });
}
