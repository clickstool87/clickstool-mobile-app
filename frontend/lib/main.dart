import 'package:flutter/material.dart';

import 'app/clicksone_app.dart';
import 'core/firebase/firebase_setup.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Only starts when the FIREBASE_* build settings are given.
  await FirebaseSetup.initialize();
  runApp(const ClicksoneApp());
}
