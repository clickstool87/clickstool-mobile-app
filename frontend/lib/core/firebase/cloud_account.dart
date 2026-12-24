import 'package:cloud_firestore/cloud_firestore.dart';

/// Firebase wants the password again before deleting the account (the last
/// sign-in was too long ago).
class PasswordNeeded implements Exception {
  const PasswordNeeded();

  @override
  String toString() => 'Please enter your password to delete your account.';
}

/// Deletes everything in Firestore that belongs to the client [uid]: chats
/// (messages and attachment pieces), orders, notifications and profile.
/// Children go before their parents, because the rules look at the chat to
/// see who owns a message.
Future<void> deleteCloudData(FirebaseFirestore db, String uid) async {
  final chats = await db
      .collection('conversations')
      .where('userId', isEqualTo: uid)
      .get();
  for (final chat in chats.docs) {
    final messages = await chat.reference.collection('messages').get();
    for (final message in messages.docs) {
      final attachment = message.data()['attachment'];
      if (attachment is Map) {
        final id = attachment['id'];
        final parts = (attachment['parts'] as num?)?.toInt() ?? 0;
        if (id is String && id.isNotEmpty) {
          final pieces = chat.reference
              .collection('attachments')
              .doc(id)
              .collection('parts');
          for (var i = 0; i < parts; i++) {
            await pieces.doc('$i').delete();
          }
        }
      }
      await message.reference.delete();
    }
    await chat.reference.delete();
  }
  final orders = await db
      .collection('orders')
      .where('userId', isEqualTo: uid)
      .get();
  for (final order in orders.docs) {
    await order.reference.delete();
  }
  final offers = await db
      .collection('offers')
      .where('userId', isEqualTo: uid)
      .get();
  for (final offer in offers.docs) {
    await offer.reference.delete();
  }
  final profile = db.collection('users').doc(uid);
  final notifications = await profile.collection('notifications').get();
  for (final notification in notifications.docs) {
    await notification.reference.delete();
  }
  await profile.delete();
}
