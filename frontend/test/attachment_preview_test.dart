import 'dart:typed_data';

import 'package:clicksone_app/core/theme/app_themes.dart';
import 'package:clicksone_app/csr/data/csr_demo_repository.dart';
import 'package:clicksone_app/csr/data/csr_models.dart';
import 'package:clicksone_app/csr/data/csr_repository.dart';
import 'package:clicksone_app/features/messages/data/chat_attachments.dart';
import 'package:clicksone_app/features/messages/data/firestore_messages_repository.dart';
import 'package:clicksone_app/features/messages/models/conversation.dart';
import 'package:clicksone_app/features/messages/widgets/chat_attachment_widgets.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'csr_dashboard_test.dart' show openDemo;

final _png = Uint8List.fromList(const [
  137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, //
  0, 0, 0, 1, 8, 6, 0, 0, 0, 31, 21, 196, 137, 0, 0, 0, 13, 73, 68, 65, 84, //
  120, 156, 99, 248, 207, 192, 240, 31, 0, 5, 0, 1, 255, 137, 153, 61, 29, //
  0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130,
]);

PickedAttachment _photo(String name) =>
    PickedAttachment(name: name, mime: 'image/png', bytes: _png, isImage: true);

void main() {
  testWidgets('Picked photos and files wait in a tray and can be removed '
      'before sending', (tester) async {
    final files = [
      _photo('one.png'),
      _photo('two.png'),
      PickedAttachment(
        name: 'brief.pdf',
        mime: 'application/pdf',
        bytes: Uint8List(2048),
        isImage: false,
      ),
    ];
    var added = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppThemes.light,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => AttachmentTray(
              files: files,
              onRemove: (i) => setState(() => files.removeAt(i)),
              onAdd: () => added++,
            ),
          ),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('attachment-tray-item-2')), findsOne);
    expect(find.text('brief.pdf'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('attachment-tray-remove-0')));
    await tester.pump();
    expect(files.map((f) => f.name), ['two.png', 'brief.pdf']);
    expect(find.byKey(const ValueKey('attachment-tray-item-2')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('attachment-tray-add')));
    expect(added, 1);
  });

  test('Files over the limit are named, not sent', () {
    expect(
      const PickedFiles([], tooBig: ['big.mov']).tooBigMessage,
      'big.mov is over 5.0 MB and was left out.',
    );
    expect(
      const PickedFiles([], tooBig: ['a.mov', 'b.mov']).tooBigMessage,
      'a.mov and 1 more are over 5.0 MB and were left out.',
    );
    expect(const PickedFiles([]).tooBigMessage, isNull);
  });

  test('The team sends a photo that the client app can read', () async {
    final db = FakeFirebaseFirestore();
    await db.collection('conversations').doc('c1').set({
      'userId': 'u1',
      'title': 'Logo design',
      'lastMessage': 'Hi',
      'lastMessageAt': Timestamp.now(),
      'unreadForTeam': 0,
      'unreadForUser': 0,
    });
    FirestoreAttachmentStore.clearCache();
    final csr = FirestoreCsrRepository(
      db,
      const CsrMember(uid: 'csr-1', email: 'csr@example.com', name: 'CSR'),
    );
    final chat = (await csr.conversations().first).single;
    await csr.sendAttachment(
      chat,
      name: 'concept.png',
      mime: 'image/png',
      bytes: _png,
      isImage: true,
    );

    final conversation = await db.collection('conversations').doc('c1').get();
    expect(conversation['lastMessage'], 'Sent a photo');
    expect(conversation['lastSenderRole'], 'team');
    expect(conversation['unreadForUser'], 1);

    final message = (await csr.messages('c1').first).single;
    expect(message.fromTeam, isTrue);
    expect(message.attachment?.isImage, isTrue);
    expect(message.visibleText, '');

    // The client's app reads the same photo.
    FirestoreAttachmentStore.clearCache();
    final app = FirestoreMessagesRepository(db, 'u1');
    final detail = await app.detail('c1');
    final attachment = detail.messages.single.attachment!;
    expect(attachment.name, 'concept.png');
    expect(await app.attachmentBytes('c1', attachment), _png);
  });

  testWidgets('A CSR sends a photo from the inbox and sees it in the chat', (
    tester,
  ) async {
    final repository = await openDemo(tester);
    await tester.tap(find.text('Inbox').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('chat-co1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('reply-attach')), findsOneWidget);

    final chat = (await repository.conversations().first).firstWhere(
      (c) => c.id == 'co1',
    );
    await tester.runAsync(
      () => repository.sendAttachment(
        chat,
        name: 'concept.png',
        mime: 'image/png',
        bytes: _png,
        isImage: true,
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.byType(ChatPhoto), findsOneWidget);
    expect(find.text('Photo'), findsNothing);
  });
}
