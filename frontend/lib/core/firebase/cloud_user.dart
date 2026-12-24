import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'country_names.dart';
import 'firebase_setup.dart';

/// The Firebase user id when Firebase is running and someone is signed in to
/// it, otherwise null. Firestore data (orders, chats, notifications) is used
/// only when this is set; see docs/FIREBASE_BACKEND.md.
String? cloudUserId() {
  if (!FirebaseSetup.ready) return null;
  return FirebaseAuth.instance.currentUser?.uid;
}

const _region = MethodChannel('clicksone.device/region');

/// The phone's country, e.g. "Pakistan": the Region setting on iPhone, the
/// SIM's country on Android. The app's language (often English (US)) says
/// nothing about where someone is, so it is used only when the phone has no
/// answer. Null when nothing is known. No permission is needed.
Future<String?> deviceCountry() async {
  try {
    final code = await _region.invokeMethod<String>('country');
    final name = countryName(code);
    if (name != null) return name;
  } on Exception {
    // Older build or a test: fall back below.
  } on Error {
    // No platform channel (tests on the computer).
  }
  return countryName(PlatformDispatcher.instance.locale.countryCode);
}

/// Saves the signed-in client's name, email and country in `users/{uid}`,
/// so the team can see who a client is and where they are from in the CSR
/// dashboard. The profile is made once; a country is added later to a
/// profile that has none. Quietly does nothing when offline.
Future<void> saveClientProfile(
  FirebaseFirestore db, {
  Future<String?> Function() country = deviceCountry,
}) async {
  final user = FirebaseAuth.instance.currentUser;
  final email = user?.email;
  if (user == null || email == null) return;
  await saveProfileFor(
    db,
    uid: user.uid,
    email: email,
    displayName: user.displayName,
    country: await country(),
  );
}

/// [saveClientProfile] for a given account (tests call it directly).
Future<void> saveProfileFor(
  FirebaseFirestore db, {
  required String uid,
  required String email,
  String? displayName,
  String? country,
}) async {
  final ref = db.collection('users').doc(uid);
  try {
    final existing = await ref.get();
    if (existing.exists) {
      final saved = existing.data()?['location'];
      final hasLocation = saved is String && saved.trim().isNotEmpty;
      if (!hasLocation && country != null) {
        await ref.update({
          'location': country,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      return;
    }
    final display = displayName?.trim() ?? '';
    final name = display.isNotEmpty ? display : email.split('@').first;
    await ref.set({
      'name': name.length > 80 ? name.substring(0, 80) : name,
      'email': email,
      'location': ?country,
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
