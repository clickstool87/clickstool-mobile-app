import 'package:clicksone_app/features/profile/screens/settings_screen.dart';
import 'package:clicksone_app/home/apex_licenses.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'settings_and_home_test.dart' show themed;

void main() {
  test('The Apex island credits three.js on the licences screen', () async {
    registerApexLicenses();
    final entries = await LicenseRegistry.licenses.toList();
    final three = entries.where(
      (e) => e.packages.contains('three.js (Apex island)'),
    );
    expect(three, isNotEmpty);
    expect(
      three.first.paragraphs.map((p) => p.text).join('\n'),
      contains('three.js authors'),
    );
  });

  testWidgets('Settings has a Licences row', (tester) async {
    await tester.pumpWidget(
      themed(const SettingsScreen(name: 'Ayesha Khan', email: 'a@b.co')),
    );
    final row = find.byKey(const ValueKey('settings-licences'));
    await tester.ensureVisible(row);
    expect(row, findsOneWidget);
    expect(find.text('Licences'), findsOneWidget);
  });
}
