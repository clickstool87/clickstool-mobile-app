import 'package:flutter/material.dart';

import 'app/clicksone_app.dart';
import 'core/firebase/firebase_setup.dart';
import 'home/apex_licenses.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The Apex island's licences, for Settings > Licences.
  registerApexLicenses();
  // Only starts when the FIREBASE_* build settings are given.
  await FirebaseSetup.initialize();
  // Open in the light/dark mode the user chose last time.
  await appThemeController.load();
  const offlineMode = bool.fromEnvironment('CLICKSONE_OFFLINE');
  runApp(const ClicksoneApp(offlineMode: offlineMode));
}
