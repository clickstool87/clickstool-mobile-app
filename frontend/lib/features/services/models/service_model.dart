import 'package:flutter/material.dart';

/// One package a service offers, for example "Basic", "Standard" or "Premium".
class ServicePackage {
  const ServicePackage({
    required this.name,
    required this.details,
    required this.price,
    this.isPopular = false,
    String? id,
  }) : _id = id;

  final String? _id;

  /// Firestore key of the package, e.g. "starter" (from the name if not set).
  String get id => _id ?? packageIdFor(name);

  final String name;
  final String details;
  final int price;
  final bool isPopular;

  String get formattedPrice => '\$$price';

  ServicePackage copyWith({String? details, int? price, bool? isPopular}) =>
      ServicePackage(
        id: id,
        name: name,
        details: details ?? this.details,
        price: price ?? this.price,
        isPopular: isPopular ?? this.isPopular,
      );
}

/// "Business Pro" -> "business-pro".
String packageIdFor(String name) => name
    .toLowerCase()
    .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
    .replaceAll(RegExp(r'^-+|-+$'), '');

/// All the data one Service screen needs. Every service uses the same
/// layout, so only this model changes between screens.
class ServiceModel {
  const ServiceModel({
    required this.id,
    required this.title,
    required this.icon,
    required this.accentColor,
    required this.rating,
    required this.reviewCount,
    required this.description,
    required this.tags,
    required this.deliveryTime,
    required this.packages,
    required this.characterName,
    required this.characterColor,
    this.characterImage,
  });

  final String id;
  final String title;

  /// Specialist character that represents this service, as on the
  /// Clicksone website (e.g. "Icon" for Branding & Brand Identity).
  final String characterName;

  /// Glow colour of the character's name and card on the Services screen.
  final Color characterColor;

  /// Asset path of the character's PNG, e.g. 'assets/characters/icon.png'.
  /// Null until the images are added; a placeholder is shown instead.
  final String? characterImage;

  /// Icon shown in the coloured icon tile (the Figma emojis are
  /// prototype placeholders only).
  final IconData icon;

  /// Theme colour of the service: icon tile, header glow and Order button.
  final Color accentColor;

  final double rating;
  final int reviewCount;
  final String description;
  final List<String> tags;
  final String deliveryTime;
  final List<ServicePackage> packages;

  /// False while a service's packages are not decided yet.
  bool get hasPackages => packages.isNotEmpty;

  /// Index of the package marked "Popular", or 0 if none is.
  int get popularIndex {
    final index = packages.indexWhere((p) => p.isPopular);
    return index == -1 ? 0 : index;
  }

  /// The same service with texts and prices from the backend.
  ServiceModel copyWith({
    String? title,
    String? characterName,
    double? rating,
    int? reviewCount,
    String? description,
    List<String>? tags,
    String? deliveryTime,
    List<ServicePackage>? packages,
  }) => ServiceModel(
    id: id,
    title: title ?? this.title,
    icon: icon,
    accentColor: accentColor,
    rating: rating ?? this.rating,
    reviewCount: reviewCount ?? this.reviewCount,
    description: description ?? this.description,
    tags: tags ?? this.tags,
    deliveryTime: deliveryTime ?? this.deliveryTime,
    packages: packages ?? this.packages,
    characterName: characterName ?? this.characterName,
    characterColor: characterColor,
    characterImage: characterImage,
  );
}
