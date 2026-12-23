import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'firebase_setup.dart';

/// The Firebase user id when Firebase is running and someone is signed in to
/// it, otherwise null. Firestore data (orders, chats, notifications) is used
/// only when this is set; see docs/FIREBASE_BACKEND.md.
String? cloudUserId() {
  if (!FirebaseSetup.ready) return null;
  return FirebaseAuth.instance.currentUser?.uid;
}

/// Saves the signed-in client's name and email in `users/{uid}` once, so the
/// team can see who a client is in the CSR dashboard. Quietly does nothing
/// when offline or already saved.
Future<void> saveClientProfile(FirebaseFirestore db) async {
  final user = FirebaseAuth.instance.currentUser;
  final email = user?.email;
  if (user == null || email == null) return;
  final ref = db.collection('users').doc(user.uid);
  try {
    if ((await ref.get()).exists) return;
    final display = user.displayName?.trim() ?? '';
    final name = display.isNotEmpty ? display : email.split('@').first;
    await ref.set({
      'name': name.length > 80 ? name.substring(0, 80) : name,
      'email': email,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  } on Exception {
    // Not needed for the app itself; the next sign-in tries again.
  }
}

/// The signed-in Firebase account's name and email, to show right away
/// while the profile loads. Null when not signed in to Firebase.
({String name, String email})? cloudUserPreview() {
  if (!FirebaseSetup.ready) return null;
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) return null;
  final email = user.email ?? '';
  final display = user.displayName?.trim() ?? '';
  return (
    name: display.isNotEmpty ? display : email.split('@').first,
    email: email,
  );
}
