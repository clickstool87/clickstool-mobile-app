import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../../core/firebase/firebase_setup.dart';
import '../models/service_model.dart';
import 'services_data.dart';

/// The service catalog. Texts and prices come from Firestore `services`
/// (public, no sign-in needed); icons, colours and character images stay in
/// the app. Falls back to [servicesData] when Firestore is empty or offline.
class ServicesRepository {
  ServicesRepository([FirebaseFirestore? db]) : _db = db;

  final FirebaseFirestore? _db;

  /// Shared by the Services tab and Order Now.
  static final shared = ServicesRepository();

  /// Updates when the catalog has been loaded from Firestore.
  final catalog = ValueNotifier<List<ServiceModel>>(servicesData);

  Future<List<ServiceModel>>? _loading;

  Future<List<ServiceModel>> load() => _loading ??= _load();

  Future<List<ServiceModel>> _load() async {
    final db = _db ?? (FirebaseSetup.ready ? FirebaseFirestore.instance : null);
    if (db == null) return catalog.value;
    try {
      final snapshot = await db.collection('services').get();
      final merged = merge(servicesData, {
        for (final doc in snapshot.docs) doc.id: doc.data(),
      });
      catalog.value = merged;
      return merged;
    } on FirebaseException catch (error) {
      debugPrint('Services from the app (Firestore: ${error.code})');
      _loading = null;
      return catalog.value;
    }
  }

  /// Applies Firestore documents to the app's services, keeping the app's
  /// order. A service with `active: false` keeps no packages (coming soon).
  static List<ServiceModel> merge(
    List<ServiceModel> local,
    Map<String, Map<String, dynamic>> remote,
  ) => [
    for (final service in local)
      if (remote[service.id] case final data?)
        _apply(service, data)
      else
        service,
  ];

  static ServiceModel _apply(ServiceModel service, Map<String, dynamic> data) {
    final packages = _packages(data);
    return service.copyWith(
      title: data['title'] as String?,
      characterName: data['specialistName'] as String?,
      description: data['description'] as String?,
      deliveryTime: data['deliveryTime'] as String?,
      rating: (data['rating'] as num?)?.toDouble(),
      reviewCount: (data['reviewCount'] as num?)?.toInt(),
      tags: (data['tags'] as List<dynamic>?)?.cast<String>(),
      packages: data['active'] == false ? const [] : packages,
    );
  }

  static List<ServicePackage>? _packages(Map<String, dynamic> data) {
    final map = data['packages'];
    if (map is! Map) return null;
    final order =
        (data['packageOrder'] as List<dynamic>?)?.cast<String>() ??
        map.keys.cast<String>().toList();
    return [
      for (final id in order)
        if (map[id] case final Map<dynamic, dynamic> package)
          ServicePackage(
            id: id,
            name: package['name'] as String? ?? id,
            details: package['details'] as String? ?? '',
            price: (package['price'] as num?)?.toInt() ?? 0,
            isPopular: package['popular'] as bool? ?? false,
          ),
    ];
  }
}
