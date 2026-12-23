import 'package:clicksone_app/csr/csr_app.dart';
import 'package:clicksone_app/csr/data/csr_auth.dart';
import 'package:clicksone_app/csr/data/csr_demo_repository.dart';
import 'package:clicksone_app/csr/data/csr_models.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:clicksone_app/csr/data/csr_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Refused implements CsrAuth {
  @override
  Future<CsrMember?> current() async => null;

  @override
  Future<CsrMember> signInWithGoogle() async => throw const NotTeamMember();

  @override
  Future<void> sendSignInLink() async {}

  @override
  Future<CsrMember?> completeSignInLink(Uri link) async => null;

  @override
  Future<void> signOut() async {}
}

/// Signed in before on this browser.
class _Remembered extends _Refused {
  @override
  Future<CsrMember?> current() async => const CsrMember(
    uid: 'admin-1',
    email: 'clicks@example.com',
    name: 'Clicks Team',
    role: 'admin',
  );
}

Future<DemoCsrRepository> openDemo(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1400, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repository = DemoCsrRepository();
  await tester.pumpWidget(
    CsrApp(auth: DemoCsrAuth(), repositoryFor: (_) => repository),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('csr-sign-in')));
  await tester.pumpAndSettle();
  return repository;
}

void main() {
  testWidgets('Demo dashboard is labelled and shows the overview', (
    tester,
  ) async {
    await openDemo(tester);
    expect(find.byKey(const ValueKey('csr-demo-label')), findsOneWidget);
    expect(find.text('New orders'), findsOneWidget);
    expect(find.text('Chats to answer'), findsOneWidget);
    expect(find.text('Waiting for a reply'), findsOneWidget);
  });

  testWidgets('Any other Google account cannot get in', (tester) async {
    await tester.pumpWidget(
      CsrApp(auth: _Refused(), repositoryFor: (_) => DemoCsrRepository()),
    );
    await tester.pumpAndSettle();
    // Only the two ways in: Google, or a link emailed to the Clicksone Gmail.
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.byKey(const ValueKey('csr-email-link')), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.byKey(const ValueKey('csr-sign-in')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Only the Clicksone Gmail'), findsOneWidget);
    expect(find.text('Overview'), findsNothing);
  });

  testWidgets('Signed in before: the dashboard opens straight away', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      CsrApp(auth: _Remembered(), repositoryFor: (_) => DemoCsrRepository()),
    );
    await tester.pumpAndSettle();
    expect(find.text('Chats to answer'), findsOneWidget);
    expect(find.text('Team'), findsNothing);
  });

  testWidgets('The sign-in link is sent to the Clicksone Gmail', (
    tester,
  ) async {
    await tester.pumpWidget(
      CsrApp(auth: _Refused(), repositoryFor: (_) => DemoCsrRepository()),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('csr-email-link')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('csr-info')), findsOneWidget);
  });

  testWidgets('A CSR replies to a client chat', (tester) async {
    await openDemo(tester);
    await tester.tap(find.text('Inbox').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('chat-co1')));
    await tester.pumpAndSettle();
    expect(find.text('Can we try a darker purple?'), findsOneWidget);
    // Client's name, then the order number in curly braces.
    expect(find.text('Ayesha Khan {#DEMOO1}'), findsWidgets);

    await tester.enterText(
      find.byKey(const ValueKey('reply-field')),
      'Sure, sending a darker version today.',
    );
    await tester.tap(find.byKey(const ValueKey('reply-send')));
    await tester.pumpAndSettle();
    expect(find.text('Sure, sending a darker version today.'), findsWidgets);
  });

  testWidgets('A CSR moves an order along', (tester) async {
    await openDemo(tester);
    await tester.tap(find.text('Orders').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('status-DEMOO2')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('In Progress').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('is now In Progress'), findsOneWidget);
    // Client name with the order number in curly braces.
    expect(find.text('Ayesha Khan {#DEMOO2}'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('orders-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pending').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('status-DEMOO2')), findsNothing);
  });

  test(
    'Live replies and status changes reach the client in Firestore',
    () async {
      final db = FakeFirebaseFirestore();
      await db.collection('orders').doc('o1').set({
        'userId': 'client-1',
        'serviceTitle': 'UI/UX Design',
        'packageName': 'Basic',
        'price': 120,
        'status': 'pending',
        'conversationId': 'c1',
        'createdAt': Timestamp.now(),
      });
      await db.collection('conversations').doc('c1').set({
        'userId': 'client-1',
        'title': 'UI/UX Design',
        'orderId': 'o1',
        'lastMessage': 'Hi',
        'lastMessageAt': Timestamp.now(),
        'unreadForTeam': 1,
        'unreadForUser': 0,
      });
      final repository = FirestoreCsrRepository(
        db,
        const CsrMember(uid: 'csr-1', email: 'csr@example.com', name: 'CSR'),
      );

      final order = (await repository.orders().first).single;
      await repository.setStatus(order, OrderStatus.inProgress);
      final chat = (await repository.conversations().first).single;
      await repository.reply(chat, 'We have started.');

      expect(
        (await db.collection('orders').doc('o1').get())['status'],
        'in_progress',
      );
      final message =
          (await db
                  .collection('conversations')
                  .doc('c1')
                  .collection('messages')
                  .get())
              .docs
              .single;
      expect(message['senderRole'], 'team');
      expect(message['text'], 'We have started.');
      final conversation = await db.collection('conversations').doc('c1').get();
      expect(conversation['unreadForUser'], 1);
      expect(conversation['unreadForTeam'], 0);
      final notices = await db
          .collection('users')
          .doc('client-1')
          .collection('notifications')
          .get();
      expect(notices.docs.map((doc) => doc['title']).toSet(), {
        'Order in progress',
        'New reply from Clicks Team',
      });
    },
  );

  testWidgets('Every page fits a phone screen', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      CsrApp(auth: DemoCsrAuth(), repositoryFor: (_) => DemoCsrRepository()),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('csr-sign-in')));
    await tester.pumpAndSettle();
    for (final page in ['Inbox', 'Orders', 'Clients', 'Overview']) {
      await tester.tap(find.text(page).last);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Inbox').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('chat-co1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('reply-field')), findsOneWidget);
    await tester.tap(find.text('Clients').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('client-demo-bilal')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Projects ('), findsOneWidget);
  });

  test('Adding a team member: app users at once, others by invite', () async {
    final db = FakeFirebaseFirestore();
    await db.collection('users').doc('u-1').set({
      'name': 'Ali',
      'email': 'ali@example.com',
    });
    final repository = FirestoreCsrRepository(
      db,
      const CsrMember(
        uid: 'admin-1',
        email: 'boss@example.com',
        name: 'Boss',
        role: 'admin',
      ),
    );

    await repository.addTeamMember(
      email: 'Ali@Example.com',
      name: '',
      role: 'csr',
    );
    await repository.addTeamMember(
      email: 'new@example.com',
      name: 'New Person',
      role: 'admin',
    );

    final ali = await db.collection('team').doc('u-1').get();
    expect(ali['role'], 'csr');
    expect(ali['active'], true);
    final invite = await db
        .collection('teamInvites')
        .doc('new@example.com')
        .get();
    expect(invite['role'], 'admin');
    expect(invite['invitedBy'], 'boss@example.com');

    final team = await repository.team().firstWhere((list) => list.length == 2);
    final entry = team.firstWhere((item) => item.email == 'ali@example.com');
    await repository.setTeamActive(entry, false);
    expect((await db.collection('team').doc('u-1').get())['active'], false);
  });
}
