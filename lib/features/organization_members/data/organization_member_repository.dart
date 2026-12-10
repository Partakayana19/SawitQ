import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/organization_member.dart';

class OrganizationMemberRepository {
  OrganizationMemberRepository(this._client);

  final SupabaseClient _client;

  Future<List<OrganizationMember>> fetchForOrganization(
    String organizationId,
  ) async {
    final rows = await _client
        .from('organization_members')
        .select()
        .eq('organization_id', organizationId)
        .order('created_at', ascending: false);
    return rows
        .map((row) => OrganizationMember.fromMap(row))
        .toList(growable: false);
  }

  Future<OrganizationMember> fetchForSignedInUser(String userId) async {
    final row = await _client
        .from('organization_members')
        .select()
        .eq('user_id', userId)
        .single();
    return OrganizationMember.fromMap(Map<String, dynamic>.from(row));
  }

  Future<void> createMemberAccount({
    required String organizationId,
    required String name,
    required String farmNumber,
    required String email,
    required String password,
  }) async {
    // The Edge Function derives the organization from the authenticated
    // manager profile; this argument remains for call-site clarity only.
    if (organizationId != _client.auth.currentUser?.id) {
      throw const AuthException(
        'Organisasi tidak sesuai dengan akun pengurus.',
      );
    }
    final response = await _client.functions.invoke(
      'createorganizationmember',
      body: {
        'full_name': name.trim(),
        'farm_number': farmNumber.trim(),
        'email': email.trim(),
        'password': password,
      },
    );
    if (response.status < 200 || response.status >= 300) {
      final body = response.data;
      final message = body is Map && body['error'] is String
          ? body['error'] as String
          : 'Akun anggota belum dapat dibuat.';
      throw AuthException(message);
    }
  }
}
