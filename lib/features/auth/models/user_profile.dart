enum SawitQRole {
  petaniMandiri('petani_mandiri', 'Petani Mandiri'),
  kelompok('kelompok', 'Kelompok Sawit'),
  kud('kud', 'KUD Sawit'),
  pekerja('pekerja', 'Pekerja Kebun'),
  pabrik('pabrik', 'Pabrik'),
  lapak('lapak', 'Lapak'),
  anggota('anggota', 'Anggota Kelompok'),
  owner('owner', 'Owner SawitQ');

  const SawitQRole(this.databaseValue, this.label);

  final String databaseValue;
  final String label;

  static SawitQRole fromDatabaseValue(String value) =>
      SawitQRole.values.firstWhere(
        (role) => role.databaseValue == value,
        orElse: () =>
            throw FormatException('Peran SawitQ tidak dikenal: $value'),
      );
}

class UserProfile {
  const UserProfile({
    required this.id,
    required this.fullName,
    required this.role,
    required this.organizationName,
    required this.phone,
    required this.preferredFarmName,
  });

  final String id;
  final String fullName;
  final SawitQRole role;
  final String organizationName;
  final String? phone;
  final String preferredFarmName;

  UserProfile copyWith({
    String? fullName,
    String? organizationName,
    String? phone,
    String? preferredFarmName,
  }) => UserProfile(
    id: id,
    fullName: fullName ?? this.fullName,
    role: role,
    organizationName: organizationName ?? this.organizationName,
    phone: phone ?? this.phone,
    preferredFarmName: preferredFarmName ?? this.preferredFarmName,
  );

  factory UserProfile.fromMap(Map<String, dynamic> map) => UserProfile(
    id: map['id'] as String,
    fullName: map['full_name'] as String? ?? 'Pengguna',
    role: SawitQRole.fromDatabaseValue(map['role'] as String),
    organizationName: map['organization_name'] as String? ?? '',
    phone: map['phone'] as String?,
    preferredFarmName: map['preferred_farm_name'] as String? ?? '',
  );
}
