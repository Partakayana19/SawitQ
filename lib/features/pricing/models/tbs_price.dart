enum TbsPriceSource {
  pabrik('pabrik', 'Pabrik'),
  lapak('lapak', 'Lapak'),
  disbun('disbun', 'DISBUN');

  const TbsPriceSource(this.value, this.label);

  final String value;
  final String label;

  static TbsPriceSource fromValue(String value) =>
      TbsPriceSource.values.firstWhere((source) => source.value == value);
}

class TbsPrice {
  const TbsPrice({
    required this.id,
    required this.source,
    required this.publisherId,
    required this.pricePerKg,
    required this.region,
    required this.effectiveDate,
    required this.note,
    required this.createdAt,
  });

  final String id;
  final TbsPriceSource source;
  final String publisherId;
  final double pricePerKg;
  final String region;
  final DateTime effectiveDate;
  final String note;
  final DateTime createdAt;

  factory TbsPrice.fromMap(Map<String, dynamic> map) => TbsPrice(
    id: map['id'] as String,
    source: TbsPriceSource.fromValue(map['source'] as String),
    publisherId: map['publisher_id'] as String,
    pricePerKg: _asDouble(map['price_per_kg']),
    region: map['region'] as String? ?? '',
    effectiveDate: DateTime.parse(map['effective_date'] as String),
    note: map['note'] as String? ?? '',
    createdAt: DateTime.parse(map['created_at'] as String),
  );
}

double _asDouble(Object? value) => switch (value) {
  num number => number.toDouble(),
  String text => double.parse(text),
  _ => throw FormatException('Nilai harga TBS tidak valid: $value'),
};
