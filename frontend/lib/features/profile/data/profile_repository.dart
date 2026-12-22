import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/api/api_client.dart';
import '../../../core/firebase/firebase_setup.dart';
import '../models/profile.dart';

/// The signed-in customer's name and email: from Firebase (any phone), or
/// from the API when Firebase isn't running (local development).
class ProfileRepository {
  const ProfileRepository(this.api, this.token);

  final ApiClient api;
  final String token;

  Future<Profile> fetch() async {
    final user = FirebaseSetup.ready ? FirebaseAuth.instance.currentUser : null;
    if (user == null) return api.fetchProfile(token);
    final email = user.email ?? '';
    var name = user.displayName?.trim() ?? '';
    try {
      final saved = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      final stored = (saved.data()?['name'] as String?)?.trim() ?? '';
      if (stored.isNotEmpty) name = stored;
    } on Exception {
      // Offline: the Firebase name is enough.
    }
    return Profile(
      id: 0,
      name: name.isEmpty ? email.split('@').first : name,
      email: email,
      location: '',
      services: const [],
    );
  }
}
