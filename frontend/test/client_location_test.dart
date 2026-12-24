import 'package:clicksone_app/core/firebase/cloud_user.dart';
import 'package:clicksone_app/core/firebase/country_names.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Country codes become names', () {
    expect(countryName('PK'), 'Pakistan');
    expect(countryName('ae'), 'United Arab Emirates');
    expect(countryName('US'), 'United States');
    expect(countryName(null), isNull);
    expect(countryName('XX'), isNull);
  });

  test('A new client is saved with the phone\'s country', () async {
    final db = FakeFirebaseFirestore();
    await saveProfileFor(
      db,
      uid: 'u1',
      email: 'sara@example.com',
      displayName: 'Sara Malik',
      country: 'Pakistan',
    );
    final doc = await db.collection('users').doc('u1').get();
    expect(doc['name'], 'Sara Malik');
    expect(doc['location'], 'Pakistan');
  });

  test(
    'An older profile without a country gets one; a set one is kept',
    () async {
      final db = FakeFirebaseFirestore();
      await db.collection('users').doc('u1').set({
        'name': 'Ayesha',
        'email': 'ayesha@example.com',
      });
      await saveProfileFor(
        db,
        uid: 'u1',
        email: 'ayesha@example.com',
        country: 'Pakistan',
      );
      expect(
        (await db.collection('users').doc('u1').get())['location'],
        'Pakistan',
      );

      await saveProfileFor(
        db,
        uid: 'u1',
        email: 'ayesha@example.com',
        country: 'United States',
      );
      expect(
        (await db.collection('users').doc('u1').get())['location'],
        'Pakistan',
      );
    },
  );

  test('No country on the phone: nothing is guessed', () async {
    final db = FakeFirebaseFirestore();
    await saveProfileFor(db, uid: 'u1', email: 'a@b.co');
    final doc = await db.collection('users').doc('u1').get();
    expect(doc.data()!.containsKey('location'), isFalse);
  });
}
