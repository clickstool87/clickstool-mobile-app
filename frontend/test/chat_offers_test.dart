import 'package:clicksone_app/core/firebase/cloud_account.dart';
import 'package:clicksone_app/core/theme/app_themes.dart';
import 'package:clicksone_app/features/messages/data/firestore_messages_repository.dart';
import 'package:clicksone_app/features/messages/models/chat_offer.dart';
import 'package:clicksone_app/features/messages/models/conversation.dart';
import 'package:clicksone_app/features/messages/screens/conversation_detail_screen.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _chat = Conversation(
  id: 'c1',
  name: 'Clicks Team',
  preview: '',
  timestamp: '',
  unreadCount: 0,
  avatarLabel: 'C',
  isDemo: false,
  kind: 'team',
);

/// A chat where the team has sent client u1 a custom offer.
Future<FakeFirebaseFirestore> _chatWithOffer() async {
  final db = FakeFirebaseFirestore();
  final chat = db.collection('conversations').doc('c1');
  await chat.set({
    'userId': 'u1',
    'title': 'Clicks Team',
    'lastMessage': 'Sent you a custom offer',
    'lastMessageAt': Timestamp.now(),
    'unreadForTeam': 0,
    'unreadForUser': 1,
  });
  await db.collection('offers').doc('o1').set({
    'userId': 'u1',
    'conversationId': 'c1',
    'serviceId': 'presentation-design',
    'serviceTitle': 'Presentation Design',
    'description': 'A 10-slide pitch deck with animations.',
    'price': 15,
    'currency': 'USD',
    'deliveryDays': 2,
    'revisions': 1,
    'includes': ['Source file'],
    'askRequirements': true,
    'status': 'pending',
    'teamSeen': true,
    'createdAt': Timestamp.now(),
  });
  await chat.collection('messages').add({
    'senderId': 'team-1',
    'senderRole': 'team',
    'text': 'Custom offer: Presentation Design (\$15)',
    'offerId': 'o1',
    'createdAt': Timestamp.now(),
  });
  return db;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  testWidgets('The team\'s offer shows as a card the client can accept', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = await _chatWithOffer();
    final repository = FirestoreMessagesRepository(db, 'u1');
    await tester.pumpWidget(
      MaterialApp(
        theme: AppThemes.light,
        home: ConversationDetailScreen(
          conversation: _chat,
          repository: repository,
        ),
      ),
    );
    await _settle(tester);

    expect(find.byKey(const ValueKey('offer-o1')), findsOneWidget);
    expect(find.text('Waiting for your answer'), findsOneWidget);
    expect(find.text('\$15'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('accept-o1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('offer-answer-confirm')));
    await _settle(tester);
    await tester.pumpAndSettle();

    final saved = await db.collection('offers').doc('o1').get();
    expect(saved['status'], 'accepted');
    expect(saved['teamSeen'], isFalse);
    expect(find.byKey(const ValueKey('accept-o1')), findsNothing);
    expect(find.text('Accepted'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('view-order-o1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('order-details-o1')), findsOneWidget);
    expect(find.text('Expected delivery'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('order-total')),
        matching: find.text('\$15'),
      ),
      findsOneWidget,
    );
  });

  test('Declining tells the team; Delete Account removes offers', () async {
    final db = await _chatWithOffer();
    final repository = FirestoreMessagesRepository(db, 'u1');
    final offer = (await repository.offers().first).single;
    expect(offer.status, OfferStatus.pending);
    await repository.answerOffer(offer, accept: false);
    expect(
      (await db.collection('offers').doc('o1').get())['status'],
      'declined',
    );

    await deleteCloudData(db, 'u1');
    expect((await db.collection('offers').get()).docs, isEmpty);
  });
}
