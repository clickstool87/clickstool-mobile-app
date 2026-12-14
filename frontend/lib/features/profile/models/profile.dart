import 'profile_service.dart';

class Profile {
  const Profile({
    required this.id,
    required this.name,
    required this.email,
    required this.location,
    required this.services,
  });

  final int id;
  final String name;
  final String email;
  final String location;
  final List<ProfileService> services;

  factory Profile.fromJson(Map<String, dynamic> json) => Profile(
    id: json['id'] as int,
    name: json['name'] as String,
    email: json['email'] as String,
    location: json['location'] as String,
    services: (json['services'] as List<dynamic>)
        .map((item) => ProfileService.fromJson(item as Map<String, dynamic>))
        .toList(),
  );
}
