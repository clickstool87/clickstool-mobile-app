import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'package:clicksone_app/features/services/data/services_data.dart';

/// firestore_seed/seed.json must match the app's services, so the prices the
/// Firestore rules check are the prices the app shows. To write it again
/// after changing services_data.dart:
///   UPDATE_SEED=1 flutter test test/firestore_seed_test.dart
void main() {
  test('seed.json matches the app services', () {
    final file = File('firestore_seed/seed.json');
    final expected =
        '${const JsonEncoder.withIndent('  ').convert(buildSeed())}\n';
    if (Platform.environment['UPDATE_SEED'] == '1') {
      file.writeAsStringSync(expected);
    }
    expect(file.readAsStringSync(), expected);
  });
}

String _hex(Color color) =>
    '#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';

Map<String, Object> buildSeed() => {
  'services': {
    for (final (i, s) in servicesData.indexed)
      s.id: {
        'title': s.title,
        'specialistName': s.characterName,
        'description': s.description,
        'tags': s.tags,
        'deliveryTime': s.deliveryTime,
        'rating': s.rating,
        'reviewCount': s.reviewCount,
        'accentColor': _hex(s.accentColor),
        'characterColor': _hex(s.characterColor),
        'sortOrder': i + 1,
        'active': s.hasPackages,
        'packages': {
          for (final p in s.packages)
            p.id: {
              'name': p.name,
              'details': p.details,
              'price': p.price,
              'popular': p.isPopular,
            },
        },
        'packageOrder': [for (final p in s.packages) p.id],
      },
  },
  'plans': {
    'launch': {
      'name': 'Launch',
      'priceMonthly': 1500,
      'description':
          'For businesses beginning to build a consistent creative pipeline.',
      'activeRequests': 1,
      'popular': false,
      'includesLead': '',
      'includes': [
        'Unlimited Request Queue',
        'Presentation Design',
        'Graphic Design',
        'Social Creatives',
        'Marketing Collateral',
        'Shared Creative Support',
        'Creative Workspace',
      ],
      'sortOrder': 1,
    },
    'growth': {
      'name': 'Growth',
      'priceMonthly': 2750,
      'description': 'For teams with consistent weekly creative demand.',
      'activeRequests': 2,
      'popular': true,
      'includesLead': 'Everything in Launch, plus:',
      'includes': [
        'Dedicated Creative Support',
        'Website & Digital Design',
        'UI/UX Support',
        'Limited Motion',
        'Slack / Teams',
        'Monthly Creative Review',
        'Priority Support',
      ],
      'sortOrder': 2,
    },
    'partner': {
      'name': 'Partner',
      'priceMonthly': 4500,
      'description':
          'For businesses that need an extension of their internal creative department.',
      'activeRequests': 3,
      'popular': false,
      'includesLead': '',
      'includes': [
        'Dedicated Creative Team',
        'Dedicated Creative Lead',
        'Presentation Design',
        'Branding Support',
        'Graphic Design',
        'Web & UI/UX',
        'Video & Motion',
        'Slack / Teams',
        'Biweekly Creative Review',
        'Priority Production',
      ],
      'sortOrder': 3,
    },
  },
};
