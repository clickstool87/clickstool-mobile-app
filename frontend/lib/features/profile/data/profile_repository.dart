import '../../../core/api/api_client.dart';
import '../models/profile.dart';

class ProfileRepository {
  const ProfileRepository(this.api, this.token);

  final ApiClient api;
  final String token;

  Future<Profile> fetch() => api.fetchProfile(token);
}
