import 'package:flutter_test/flutter_test.dart';
import 'package:sawitq/features/auth/models/user_profile.dart';

void main() {
  test('profil memetakan role dari nilai database', () {
    final profile = UserProfile.fromMap({
      'id': 'user-123',
      'full_name': 'Sari Tani',
      'role': 'kud',
      'organization_name': 'KUD Makmur',
      'phone': '08123456789',
      'preferred_farm_name': 'Kebun Sejahtera',
    });

    expect(profile.id, 'user-123');
    expect(profile.fullName, 'Sari Tani');
    expect(profile.role, SawitQRole.kud);
    expect(profile.role.label, 'KUD Sawit');
    expect(profile.organizationName, 'KUD Makmur');
    expect(profile.phone, '08123456789');
    expect(profile.preferredFarmName, 'Kebun Sejahtera');
  });

  test('owner internal dikenali dan role yang tak terdaftar ditolak', () {
    expect(SawitQRole.fromDatabaseValue('owner'), SawitQRole.owner);
    expect(
      () => SawitQRole.fromDatabaseValue('superadmin'),
      throwsFormatException,
    );
  });
}
