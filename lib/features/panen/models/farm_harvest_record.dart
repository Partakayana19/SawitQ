enum FarmHarvestMethod {
  timbangTph('timbang_tph', 'Timbang TPH'),
  bagiRata('bagi_rata', 'Bagi Rata'),
  bagiTandan('bagi_tandan', 'Bagi Tandan');

  const FarmHarvestMethod(this.databaseValue, this.label);

  final String databaseValue;
  final String label;

  static FarmHarvestMethod fromDatabaseValue(String value) =>
      FarmHarvestMethod.values.firstWhere(
        (method) => method.databaseValue == value,
        orElse: () =>
            throw FormatException('Metode panen tidak dikenal: $value'),
      );
}

class FarmHarvestRecord {
  const FarmHarvestRecord({
    required this.id,
    required this.farmId,
    required this.periodStartDate,
    required this.periodEndDate,
    required this.method,
    required this.tphName,
    required this.weightKg,
    required this.bunchCount,
    required this.shareCount,
    required this.notes,
  });

  final String id;
  final String farmId;
  final DateTime periodStartDate;
  final DateTime periodEndDate;
  DateTime get date => periodEndDate;
  final FarmHarvestMethod method;
  final String? tphName;
  final double? weightKg;
  final int? bunchCount;
  final int? shareCount;
  final String? notes;

  double? get averageBunchWeightKg {
    final weight = weightKg;
    final bunches = bunchCount;
    if (method != FarmHarvestMethod.timbangTph ||
        weight == null ||
        bunches == null ||
        bunches <= 0) {
      return null;
    }
    return weight / bunches;
  }

  factory FarmHarvestRecord.fromMap(Map<String, dynamic> map) =>
      FarmHarvestRecord(
        id: map['id'] as String,
        farmId: map['farm_id'] as String,
        periodStartDate: DateTime.parse(
          map['period_start_date'] as String? ?? map['harvest_date'] as String,
        ),
        periodEndDate: DateTime.parse(
          map['period_end_date'] as String? ?? map['harvest_date'] as String,
        ),
        method: FarmHarvestMethod.fromDatabaseValue(map['method'] as String),
        tphName: map['tph_name'] as String?,
        weightKg: (map['weight_kg'] as num?)?.toDouble(),
        bunchCount: map['bunch_count'] as int?,
        shareCount: map['share_count'] as int?,
        notes: map['notes'] as String?,
      );
}
