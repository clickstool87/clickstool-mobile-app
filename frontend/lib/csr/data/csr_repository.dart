import 'dart:async';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../features/messages/data/chat_attachments.dart';
import 'csr_models.dart';

/// Everything the CSR dashboard reads and changes. The live version works on
/// the same Firestore data as the app, so a change here shows in the
/// client's app at once.
abstract class CsrRepository {
  /// True for the labelled demo data.
  bool get isDemo;

  Stream<List<CsrOrder>> orders();
  Stream<List<CsrConversation>> conversations();
  Stream<List<CsrMessage>> messages(String conversationId);
  Stream<Map<String, CsrClient>> clients();

  /// Moves an order along and tells the client in their app.
  Future<void> setStatus(CsrOrder order, OrderStatus status);

  /// Replies in a chat as "Clicks Team" and tells the client.
  Future<void> reply(CsrConversation conversation, String text);

  /// Sends a photo or file in a chat as "Clicks Team" and tells the client.
  Future<void> sendAttachment(
    CsrConversation conversation, {
    required String name,
    required String mime,
    required Uint8List bytes,
    required bool isImage,
  });

  /// The bytes of a photo or file in a chat.
  Future<Uint8List> attachmentBytes(
    String conversationId,
    MessageAttachment attachment,
  );

  /// The signed-in team member's id, for their own reactions.
  String get memberId;

  /// Sets this team member's reaction on a message; null removes it.
  Future<void> react(String conversationId, String messageId, String? emoji);

  /// The team has read the chat.
  Future<void> markRead(String conversationId);

  /// Shows "Typing..." in the client's app for a few seconds.
  Future<void> typing(String conversationId);

  /// Everyone with dashboard access. Admins also see switched-off people and
  /// invited emails; CSRs see only who is active now ([activeOnly]).
  Stream<List<TeamEntry>> team({bool activeOnly = false});

  /// Admins: gives an email CSR (or admin) access. Someone with a Clicksone
  /// account gets it at once (returns false); anyone else gets an invite
  /// that turns into access when they join (returns true).
  Future<bool> addTeamMember({
    required String email,
    required String name,
    required String role,
  });

  /// Admins: switches someone's access on or off.
  Future<void> setTeamActive(TeamEntry entry, bool active);

  /// Admins: takes someone off the team (or cancels an invite).
  Future<void> removeTeamMember(TeamEntry entry);

  /// Admins: emails an invited person a link that signs them in to the
  /// dashboard and turns their invite into access.
  Future<InviteEmail> sendInviteEmail(String email);
}

/// What happened to an invite email.
enum InviteEmail {
  sent,

  /// Email-link sign-in is switched off in Firebase Authentication.
  notEnabled,
  failed,
}

/// Turns an email into the ID used for invites.
String inviteId(String email) => email.trim().toLowerCase();

class FirestoreCsrRepository implements CsrRepository {
  FirestoreCsrRepository(this.db, this.member, {this.auth});

  final FirebaseFirestore db;
  final CsrMember member;

  /// Sends invite emails; null in tests.
  final FirebaseAuth? auth;

  final _lastTyping = <String, DateTime>{};

  @override
  bool get isDemo => false;

  @override
  Stream<List<CsrOrder>> orders() => db
      .collection('orders')
      .orderBy('createdAt', descending: true)
      .limit(300)
      .snapshots()
      .map(
        (snapshot) => [
          for (final doc in snapshot.docs)
            CsrOrder(
              order: ServiceOrder.fromMap(doc.id, doc.data()),
              userId: doc.data()['userId'] as String? ?? '',
            ),
        ],
      );

  @override
  Stream<List<CsrConversation>> conversations() => db
      .collection('conversations')
      .orderBy('lastMessageAt', descending: true)
      .limit(300)
      .snapshots()
      .map(
        (snapshot) => [
          for (final doc in snapshot.docs)
            CsrConversation.fromMap(doc.id, doc.data()),
        ],
      );

  @override
  Stream<List<CsrMessage>> messages(String conversationId) => db
      .collection('conversations')
      .doc(conversationId)
      .collection('messages')
      .orderBy('createdAt')
      .snapshots()
      .map(
        (snapshot) => [
          for (final doc in snapshot.docs)
            CsrMessage.fromMap(doc.id, doc.data()),
        ],
      );

  @override
  Stream<Map<String, CsrClient>> clients() => db
      .collection('users')
      .limit(1000)
      .snapshots()
      .map(
        (snapshot) => {
          for (final doc in snapshot.docs)
            doc.id: CsrClient(
              uid: doc.id,
              name: doc.data()['name'] as String? ?? 'Client',
              email: doc.data()['email'] as String? ?? '',
            ),
        },
      );

  @override
  Future<void> setStatus(CsrOrder order, OrderStatus status) async {
    final batch = db.batch()
      ..update(db.collection('orders').doc(order.id), {
        'status': status.value,
        'updatedAt': FieldValue.serverTimestamp(),
      })
      ..set(
        db
            .collection('users')
            .doc(order.userId)
            .collection('notifications')
            .doc(),
        {
          'type': 'order',
          'title': 'Order ${status.label.toLowerCase()}',
          'body':
              'Your ${order.order.serviceTitle} order ${order.order.number} '
              'is now ${status.label}.',
          'orderId': order.id,
          'conversationId': order.order.conversationId ?? '',
          'read': false,
          'createdAt': FieldValue.serverTimestamp(),
        },
      );
    await batch.commit();
  }

  @override
  Future<void> reply(CsrConversation conversation, String text) async {
    final body = text.trim();
    if (body.isEmpty) return;
    await _post(conversation, text: body, preview: body);
  }

  late final _files = FirestoreAttachmentStore(db);

  @override
  Future<void> sendAttachment(
    CsrConversation conversation, {
    required String name,
    required String mime,
    required Uint8List bytes,
    required bool isImage,
  }) async {
    final (id, parts) = await _files.save(conversation.id, member.uid, bytes);
    final attachment = MessageAttachment(
      id: id,
      name: name.length > 120 ? name.substring(name.length - 120) : name,
      mime: mime,
      size: bytes.length,
      parts: parts,
      isImage: isImage,
    );
    await _post(
      conversation,
      text: attachment.fallbackText,
      attachment: attachment,
      preview: isImage ? 'Sent a photo' : 'Sent a file: ${attachment.name}',
    );
  }

  @override
  Future<Uint8List> attachmentBytes(
    String conversationId,
    MessageAttachment attachment,
  ) => _files.load(conversationId, attachment);

  @override
  String get memberId => member.uid;

  @override
  Future<void> react(String conversationId, String messageId, String? emoji) =>
      db
          .collection('conversations')
          .doc(conversationId)
          .collection('messages')
          .doc(messageId)
          .update({'reactions.${member.uid}': emoji ?? FieldValue.delete()});

  /// Adds a team message, updates the chat and notifies the client.
  Future<void> _post(
    CsrConversation conversation, {
    required String text,
    required String preview,
    MessageAttachment? attachment,
  }) async {
    final body = preview;
    final ref = db.collection('conversations').doc(conversation.id);
    final batch = db.batch()
      ..set(ref.collection('messages').doc(), {
        'senderId': member.uid,
        'senderRole': 'team',
        'text': text,
        'attachment': ?attachment?.toMap(),
        'createdAt': FieldValue.serverTimestamp(),
      })
      ..update(ref, {
        'lastMessage': body,
        'lastMessageAt': FieldValue.serverTimestamp(),
        'lastSenderRole': 'team',
        'unreadForTeam': 0,
        'unreadForUser': FieldValue.increment(1),
        'teamTypingAt': null,
      })
      ..set(
        db
            .collection('users')
            .doc(conversation.userId)
            .collection('notifications')
            .doc(),
        {
          'type': 'message',
          'title': 'New reply from Clicks Team',
          'body': body.length > 140 ? '${body.substring(0, 140)}…' : body,
          'orderId': conversation.orderId,
          'conversationId': conversation.id,
          'read': false,
          'createdAt': FieldValue.serverTimestamp(),
        },
      );
    await batch.commit();
  }

  @override
  Future<void> markRead(String conversationId) => db
      .collection('conversations')
      .doc(conversationId)
      .update({'unreadForTeam': 0});

  @override
  Future<void> typing(String conversationId) async {
    // At most every 3 seconds; the app shows "Typing..." for 6.
    final last = _lastTyping[conversationId];
    if (last != null && DateTime.now().difference(last).inSeconds < 3) return;
    _lastTyping[conversationId] = DateTime.now();
    try {
      await db.collection('conversations').doc(conversationId).update({
        'teamTypingAt': FieldValue.serverTimestamp(),
      });
    } on Exception {
      // Typing is only a nicety.
    }
  }

  @override
  Stream<List<TeamEntry>> team({bool activeOnly = false}) {
    final controller = StreamController<List<TeamEntry>>();
    var members = <TeamEntry>[];
    var invites = <TeamEntry>[];
    void emit() {
      final all = [...members, ...invites]
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      controller.add(all);
    }

    final subscriptions = [
      (activeOnly
              ? db.collection('team').where('active', isEqualTo: true)
              : db.collection('team'))
          .snapshots()
          .listen((snapshot) {
            members = [
              for (final doc in snapshot.docs)
                TeamEntry(
                  id: doc.id,
                  email: doc.data()['email'] as String? ?? '',
                  name: doc.data()['name'] as String? ?? 'Team member',
                  role: doc.data()['role'] as String? ?? 'csr',
                  active: doc.data()['active'] as bool? ?? true,
                ),
            ];
            emit();
          }, onError: controller.addError),
      if (!activeOnly)
        db.collection('teamInvites').snapshots().listen((snapshot) {
          invites = [
            for (final doc in snapshot.docs)
              TeamEntry(
                id: doc.id,
                email: doc.data()['email'] as String? ?? doc.id,
                name: doc.data()['name'] as String? ?? doc.id,
                role: doc.data()['role'] as String? ?? 'csr',
                active: doc.data()['active'] as bool? ?? true,
                invited: true,
              ),
          ];
          emit();
        }, onError: controller.addError),
    ];
    controller.onCancel = () async {
      for (final subscription in subscriptions) {
        await subscription.cancel();
      }
    };
    return controller.stream;
  }

  @override
  Future<bool> addTeamMember({
    required String email,
    required String name,
    required String role,
  }) async {
    final address = inviteId(email);
    final cleanName = name.trim().isEmpty
        ? address.split('@').first
        : name.trim();
    // Someone who already uses the Clicksone app: access straight away.
    final users = await db
        .collection('users')
        .where('email', isEqualTo: address)
        .limit(1)
        .get();
    if (users.docs.isNotEmpty) {
      await db.collection('team').doc(users.docs.first.id).set({
        'email': address,
        'name': cleanName,
        'role': role,
        'active': true,
        'invitedBy': member.email,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return false;
    }
    // Anyone else: an invite they accept by signing in to the dashboard.
    await db.collection('teamInvites').doc(address).set({
      'email': address,
      'name': cleanName,
      'role': role,
      'active': true,
      'invitedBy': member.email,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return true;
  }

  @override
  Future<InviteEmail> sendInviteEmail(String email) async {
    final sender = auth;
    if (sender == null) return InviteEmail.failed;
    final address = inviteId(email);
    try {
      await sender.sendSignInLinkToEmail(
        email: address,
        actionCodeSettings: ActionCodeSettings(
          url:
              '${Uri.base.origin}/?invite=${Uri.encodeQueryComponent(address)}',
          handleCodeInApp: true,
        ),
      );
      return InviteEmail.sent;
    } on FirebaseAuthException catch (error) {
      return error.code == 'operation-not-allowed'
          ? InviteEmail.notEnabled
          : InviteEmail.failed;
    }
  }

  @override
  Future<void> setTeamActive(TeamEntry entry, bool active) => db
      .collection(entry.invited ? 'teamInvites' : 'team')
      .doc(entry.id)
      .update({
        'active': active,
        if (!entry.invited) 'updatedAt': FieldValue.serverTimestamp(),
      });

  @override
  Future<void> removeTeamMember(TeamEntry entry) => db
      .collection(entry.invited ? 'teamInvites' : 'team')
      .doc(entry.id)
      .delete();
}
