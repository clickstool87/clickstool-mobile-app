import 'package:firebase_auth/firebase_auth.dart';

import 'firebase_setup.dart';

/// The Firebase user id when Firebase is running and someone is signed in to
/// it, otherwise null. Firestore data (orders, chats, notifications) is used
/// only when this is set; see docs/FIREBASE_BACKEND.md.
String? cloudUserId() {
  if (!FirebaseSetup.ready) return null;
  return FirebaseAuth.instance.currentUser?.uid;
}
