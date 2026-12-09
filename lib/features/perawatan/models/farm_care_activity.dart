enum FarmCareType {
  pemupukan('pemupukan', 'Pemupukan'),
  penyemprotan('penyemprotan', 'Penyemprotan'),
  kastrasi('kastrasi', 'Kastrasi'),
  sanitasi('sanitasi', 'Sanitasi'),
  pruning('pruning', 'Pruning'),
  lainnya('lainnya', 'Lainnya');

  const FarmCareType(this.databaseValue, this.label);

  final String databaseValue;
  final String label;

  static FarmCareType fromDatabaseValue(String value) =>
      FarmCareType.values.firstWhere(
        (type) => type.databaseValue == value,
        orElse: () =>
            throw FormatException('Jenis perawatan tidak dikenal: $value'),
      );
}

class FarmCareActivity {
  const FarmCareActivity({
    required this.id,
    required this.farmId,
    required this.type,
    required this.date,
    required this.status,
    required this.completedAt,
    required this.productName,
    required this.customActivityName,
    required this.quantity,
    required this.dosePerPalm,
    required this.unit,
    required this.cost,
    required this.notes,
    required this.actualQuantity,
    required this.actualCost,
    required this.completionNotes,
  });

  final String id;
  final String farmId;
  final FarmCareType type;
  final DateTime date;
  final String status;
  final DateTime? completedAt;
  final String? productName;
  final String? customActivityName;
  final double? quantity;
  final double? dosePerPalm;
  final String? unit;
  final double cost;
  final String? notes;
  final double? actualQuantity;
  final double? actualCost;
  final String? completionNotes;

  factory FarmCareActivity.fromMap(Map<String, dynamic> map) =>
      FarmCareActivity(
        id: map['id'] as String,
        farmId: map['farm_id'] as String,
        type: FarmCareType.fromDatabaseValue(map['activity_type'] as String),
        date: DateTime.parse(map['activity_date'] as String),
        status: map['status'] as String,
        completedAt: map['completed_at'] == null
            ? null
            : DateTime.parse(map['completed_at'] as String),
        productName: map['product_name'] as String?,
        customActivityName: map['custom_activity_name'] as String?,
        quantity: (map['quantity'] as num?)?.toDouble(),
        dosePerPalm: (map['dose_per_palm'] as num?)?.toDouble(),
        unit: map['unit'] as String?,
        cost: (map['cost'] as num).toDouble(),
        notes: map['notes'] as String?,
        actualQuantity: (map['actual_quantity'] as num?)?.toDouble(),
        actualCost: (map['actual_cost'] as num?)?.toDouble(),
        completionNotes: map['completion_notes'] as String?,
      );
}
