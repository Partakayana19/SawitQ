import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/user_profile.dart';

class UserProfileRepository {
  UserProfileRepository(this._client);

  final SupabaseClient _client;

  Future<UserProfile> fetchForUser(String userId) async {
    final row = await _client
        .from('profiles')
        .select(
          'id, full_name, role, organization_name, phone, preferred_farm_name',
        )
        .eq('id', userId)
        .single();
    return UserProfile.fromMap(row);
  }

  Future<UserProfile> updateEditableProfile({
    required String userId,
    required String fullName,
    required String organizationName,
    required String? phone,
    required String preferredFarmName,
  }) async {
    final normalizedPhone = phone?.trim();
    await _client
        .from('profiles')
        .update({
          'full_name': fullName.trim(),
          'organization_name': organizationName.trim(),
          'phone': normalizedPhone == null || normalizedPhone.isEmpty
              ? null
              : normalizedPhone,
          'preferred_farm_name': preferredFarmName.trim(),
        })
        .eq('id', userId);
    return fetchForUser(userId);
  }
}
