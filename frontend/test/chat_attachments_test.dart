import 'dart:typed_data';

import 'package:clicksone_app/core/theme/app_themes.dart';
import 'package:clicksone_app/features/messages/data/chat_attachments.dart';
import 'package:clicksone_app/features/messages/data/firestore_messages_repository.dart';
import 'package:clicksone_app/features/messages/models/conversation.dart';
import 'package:clicksone_app/features/messages/screens/conversation_detail_screen.dart';
import 'package:clicksone_app/features/messages/widgets/chat_attachment_widgets.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _chat = Conversation(
  id: 'c1',
  name: 'Logo design',
  preview: '',
  timestamp: '',
  unreadCount: 0,
  avatarLabel: 'C',
  isDemo: false,
  kind: 'team',
);

Future<FakeFirebaseFirestore> _db() async {
  final db = FakeFirebaseFirestore();
  await db.collection('conversations').doc('c1').set({
    'userId': 'u1',
    'title': 'Logo design',
    'lastMessage': 'Hi',
    'unreadForTeam': 0,
    'unreadForUser': 0,
  });
  return db;
}

Uint8List _bytes(int length) =>
    Uint8List.fromList(List.generate(length, (i) => i % 251));

/// A tiny real PNG (1x1), so Image.memory can decode it.
final _png = Uint8List.fromList(const [
  137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, //
  0, 0, 0, 1, 8, 6, 0, 0, 0, 31, 21, 196, 137, 0, 0, 0, 13, 73, 68, 65, 84, //
  120, 156, 99, 248, 207, 192, 240, 31, 0, 5, 0, 1, 255, 137, 153, 61, 29, //
  0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130,
]);

void main() {
  setUp(FirestoreAttachmentStore.clearCache);

  test('A file is stored in pieces and read back whole', () async {
    final db = await _db();
    final chat = FirestoreMessagesRepository(db, 'u1');
    final file = _bytes(1500 * 1024);

    final sent = await chat.sendAttachment(
      'c1',
      name: 'brief.pdf',
      mime: 'application/pdf',
      bytes: file,
      isImage: false,
    );

    final attachment = sent.attachment!;
    expect(attachment.parts, 3);
    final parts = await db
        .collection('conversations/c1/attachments/${attachment.id}/parts')
        .get();
    expect(parts.docs, hasLength(3));

    final conversation = await db.collection('conversations').doc('c1').get();
    expect(conversation['lastMessage'], 'Sent a file: brief.pdf');
    expect(conversation['unreadForTeam'], 1);

    // Read it back as someone else would (nothing in memory).
    FirestoreAttachmentStore.clearCache();
    final detail = await chat.detail('c1');
    final stored = detail.messages.single.attachment!;
    expect(stored.name, 'brief.pdf');
    expect(stored.isImage, isFalse);
    expect(detail.messages.single.body, 'File: brief.pdf');
    expect(await chat.attachmentBytes('c1', stored), file);
  });

  test('Files over 5 MB are refused', () async {
    final chat = FirestoreMessagesRepository(await _db(), 'u1');
    expect(
      () => chat.sendAttachment(
        'c1',
        name: 'big.zip',
        mime: 'application/zip',
        bytes: _bytes(maxAttachmentBytes + 1),
        isImage: false,
      ),
      throwsA(isA<AttachmentTooBig>()),
    );
  });

  test('File types are guessed from the name', () {
    expect(mimeFor('Brief.PDF'), 'application/pdf');
    expect(mimeFor('photo.jpeg'), 'image/jpeg');
    expect(mimeFor('notes'), 'application/octet-stream');
    expect(photoStamp(DateTime(2026, 12, 22, 9, 5)), '22 Dec 09-05');
  });

  testWidgets('The chat shows a sent photo and a file card', (tester) async {
    final db = await _db();
    final chat = FirestoreMessagesRepository(db, 'u1');
    await tester.runAsync(() async {
      await chat.sendAttachment(
        'c1',
        name: 'logo.png',
        mime: 'image/png',
        bytes: _png,
        isImage: true,
      );
      await chat.sendAttachment(
        'c1',
        name: 'brief.pdf',
        mime: 'application/pdf',
        bytes: _bytes(2048),
        isImage: false,
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppThemes.light,
        home: ConversationDetailScreen(conversation: _chat, repository: chat),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump(const Duration(milliseconds: 50));
    }

    expect(find.byType(ChatPhoto), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('brief.pdf'), findsOneWidget);
    expect(find.text('2 KB · Tap to download'), findsOneWidget);
    // The "File: ..." / "Photo" text is for chat lists, not the bubble.
    expect(find.text('File: brief.pdf'), findsNothing);
    expect(find.text('Photo'), findsNothing);
  });

  testWidgets('The attach button offers photos, camera and files', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppThemes.light,
        home: const ConversationDetailScreen(conversation: _chat),
      ),
    );
    await tester.pump();
    await tester.tap(find.byTooltip('Attach file'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('attach-gallery')), findsOneWidget);
    expect(find.byKey(const ValueKey('attach-camera')), findsOneWidget);
    expect(find.byKey(const ValueKey('attach-file')), findsOneWidget);
    expect(find.textContaining('coming soon'), findsNothing);
  });
}
