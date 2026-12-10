import 'package:flutter_test/flutter_test.dart';
import 'package:sawitq/features/organization_members/models/organization_member.dart';

void main() {
  test('anggota memetakan nama dan nomor kebun dari database', () {
    final member = OrganizationMember.fromMap({
      'id': 'member-123',
      'member_name': 'Sari Tani',
      'farm_number': 'KBN-014',
      'email': 'sari@example.test',
      'user_id': 'auth-user-123',
    });

    expect(member.id, 'member-123');
    expect(member.name, 'Sari Tani');
    expect(member.farmNumber, 'KBN-014');
    expect(member.email, 'sari@example.test');
    expect(member.hasLogin, isTrue);
  });

  test('anggota lama tanpa login tetap dapat dibaca', () {
    final member = OrganizationMember.fromMap({
      'id': 'member-legacy',
      'member_name': 'Budi',
      'farm_number': 'KBN-015',
      'email': null,
      'user_id': null,
    });

    expect(member.email, isNull);
    expect(member.hasLogin, isFalse);
  });
}
