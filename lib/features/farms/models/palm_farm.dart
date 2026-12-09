class PalmFarm {
  const PalmFarm({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.areaHectares,
    required this.address,
    required this.soilType,
    required this.plantingYear,
    required this.normalCount,
    required this.abnormalCount,
    required this.sisipanCount,
    required this.sawitJantanCount,
    required this.createdAt,
  });

  final String id;
  final String ownerId;
  final String name;
  final double areaHectares;
  final String address;
  final String soilType;
  final int? plantingYear;
  final int normalCount;
  final int abnormalCount;
  final int sisipanCount;
  final int sawitJantanCount;
  final DateTime createdAt;

  int get totalPalms =>
      normalCount + abnormalCount + sisipanCount + sawitJantanCount;

  int? get ageYears =>
      plantingYear == null ? null : DateTime.now().year - plantingYear!;

  PalmFarm copyWith({int? plantingYear}) => PalmFarm(
    id: id,
    ownerId: ownerId,
    name: name,
    areaHectares: areaHectares,
    address: address,
    soilType: soilType,
    plantingYear: plantingYear ?? this.plantingYear,
    normalCount: normalCount,
    abnormalCount: abnormalCount,
    sisipanCount: sisipanCount,
    sawitJantanCount: sawitJantanCount,
    createdAt: createdAt,
  );

  factory PalmFarm.fromMap(Map<String, dynamic> map) => PalmFarm(
    id: map['id'] as String,
    ownerId: map['owner_id'] as String,
    name: map['name'] as String,
    areaHectares: (map['area_hectares'] as num).toDouble(),
    address: map['address'] as String,
    soilType: map['soil_type'] as String? ?? 'mineral',
    plantingYear: map['planting_year'] as int?,
    normalCount: map['normal_count'] as int,
    abnormalCount: map['abnormal_count'] as int,
    sisipanCount: map['sisipan_count'] as int,
    sawitJantanCount: map['sawit_jantan_count'] as int,
    createdAt: DateTime.parse(map['created_at'] as String),
  );
}

class FarmSisipanBatch {
  const FarmSisipanBatch({
    required this.id,
    required this.farmId,
    required this.plantedYear,
    required this.count,
  });

  final String id;
  final String farmId;
  final int plantedYear;
  final int count;

  int get ageYears => DateTime.now().year - plantedYear;

  factory FarmSisipanBatch.fromMap(Map<String, dynamic> map) =>
      FarmSisipanBatch(
        id: map['id'] as String,
        farmId: map['farm_id'] as String,
        plantedYear: map['planted_year'] as int,
        count: map['count'] as int,
      );
}
