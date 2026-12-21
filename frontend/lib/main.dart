import 'package:flutter/material.dart';

import 'app/clicksone_app.dart';
import 'core/firebase/firebase_setup.dart';
import 'features/home/widgets/apex_scene.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Start preparing the Home island right away, in the background.
  ApexScene.warmUp();
  // Only starts when the FIREBASE_* build settings are given.
  await FirebaseSetup.initialize();
  // Open in the light/dark mode the user chose last time.
  await appThemeController.load();
  const offlineMode = bool.fromEnvironment('CLICKSONE_OFFLINE');
  runApp(const ClicksoneApp(offlineMode: offlineMode));
}
