import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'csr/csr_app.dart';
import 'csr/data/csr_auth.dart';
import 'csr/data/csr_demo_repository.dart';
import 'csr/data/csr_repository.dart';

/// The CSR dashboard (web). Run or build it with this file as the target:
///
///   flutter run -d chrome -t lib/main_csr.dart --dart-define-from-file=csr_web.json
///   flutter build web -t lib/main_csr.dart --dart-define-from-file=csr_web.json
///
/// csr_web.json holds the Firebase web app's settings (see docs/CSR_DASHBOARD.md).
/// Without them the dashboard opens with labelled demo data.
const _apiKey = String.fromEnvironment('CSR_FIREBASE_API_KEY');
const _appId = String.fromEnvironment('CSR_FIREBASE_APP_ID');
const _senderId = String.fromEnvironment('CSR_FIREBASE_SENDER_ID');
const _projectId = String.fromEnvironment(
  'CSR_FIREBASE_PROJECT_ID',
  defaultValue: 'clicksone',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (_apiKey.isEmpty || _appId.isEmpty) {
    runApp(
      CsrApp(auth: DemoCsrAuth(), repositoryFor: (_) => DemoCsrRepository()),
    );
    return;
  }
  await Firebase.initializeApp(
    options: const FirebaseOptions(
      apiKey: _apiKey,
      appId: _appId,
      messagingSenderId: _senderId,
      projectId: _projectId,
      authDomain: '$_projectId.firebaseapp.com',
      storageBucket: '$_projectId.firebasestorage.app',
    ),
  );
  final db = FirebaseFirestore.instance;
  runApp(
    CsrApp(
      auth: FirebaseCsrAuth(FirebaseAuth.instance, db),
      repositoryFor: (member) =>
          FirestoreCsrRepository(db, member, auth: FirebaseAuth.instance),
    ),
  );
}
