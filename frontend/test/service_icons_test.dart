import 'package:clicksone_app/features/profile/screens/profile_screen.dart';
import 'package:clicksone_app/features/services/data/services_data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:clicksone_app/core/icons/app_icons.dart';

void main() {
  test('Every service uses an open source Phosphor icon', () {
    for (final service in servicesData) {
      expect(
        service.icon.fontFamily,
        AppIcons.fontFamily,
        reason: service.title,
      );
    }
    // Each service has its own icon.
    expect(servicesData.map((s) => s.icon).toSet().length, servicesData.length);
  });

  test('Profile and Orders show the same icon and colour as the Service', () {
    for (final service in servicesData) {
      // Found by the order's service id...
      expect(profileServiceIcon('', id: service.id), service.icon);
      expect(profileServiceColor('', id: service.id), service.accentColor);
      // ...and by the title for rows that only have a name.
      expect(profileServiceIcon(service.title), service.icon);
      expect(profileServiceColor(service.title), service.accentColor);
    }
  });
}
