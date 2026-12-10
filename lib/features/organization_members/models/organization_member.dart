class OrganizationMember {
  const OrganizationMember({
    required this.id,
    required this.name,
    required this.farmNumber,
    this.email,
    this.userId,
  });

  final String id;
  final String name;
  final String farmNumber;
  final String? email;
  final String? userId;

  bool get hasLogin => userId != null;

  factory OrganizationMember.fromMap(Map<String, dynamic> map) =>
      OrganizationMember(
        id: map['id'] as String,
        name: map['member_name'] as String,
        farmNumber: map['farm_number'] as String,
        email: map['email'] as String?,
        userId: map['user_id'] as String?,
      );
}
