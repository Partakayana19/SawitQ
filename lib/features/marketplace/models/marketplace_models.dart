enum MarketplaceCategory {
  hasilKebun('hasil_kebun', 'Hasil kebun'),
  kebutuhanKebun('kebutuhan_kebun', 'Kebutuhan kebun');

  const MarketplaceCategory(this.value, this.label);

  final String value;
  final String label;

  static MarketplaceCategory fromValue(String value) =>
      MarketplaceCategory.values.firstWhere((item) => item.value == value);
}

class MarketplaceProduct {
  const MarketplaceProduct({
    required this.id,
    required this.sellerId,
    required this.name,
    required this.category,
    required this.description,
    required this.unit,
    required this.price,
    required this.stock,
    required this.active,
    required this.createdAt,
  });

  final String id;
  final String sellerId;
  final String name;
  final MarketplaceCategory category;
  final String description;
  final String unit;
  final double price;
  final double stock;
  final bool active;
  final DateTime createdAt;

  factory MarketplaceProduct.fromMap(Map<String, dynamic> map) =>
      MarketplaceProduct(
        id: map['id'] as String,
        sellerId: map['seller_id'] as String,
        name: map['name'] as String,
        category: MarketplaceCategory.fromValue(map['category'] as String),
        description: map['description'] as String? ?? '',
        unit: map['unit'] as String,
        price: _asDouble(map['price']),
        stock: _asDouble(map['stock']),
        active: map['active'] as bool? ?? true,
        createdAt: DateTime.parse(map['created_at'] as String),
      );
}

class MarketplaceOrder {
  const MarketplaceOrder({
    required this.id,
    required this.productId,
    required this.buyerId,
    required this.sellerId,
    required this.quantity,
    required this.unitPrice,
    required this.total,
    required this.status,
    required this.note,
    required this.createdAt,
    required this.productName,
    required this.productUnit,
  });

  final String id;
  final String productId;
  final String buyerId;
  final String sellerId;
  final double quantity;
  final double unitPrice;
  final double total;
  final String status;
  final String note;
  final DateTime createdAt;
  final String productName;
  final String productUnit;

  factory MarketplaceOrder.fromMap(Map<String, dynamic> map) {
    final product = map['product'] as Map<String, dynamic>? ?? const {};
    return MarketplaceOrder(
      id: map['id'] as String,
      productId: map['product_id'] as String,
      buyerId: map['buyer_id'] as String,
      sellerId: map['seller_id'] as String,
      quantity: _asDouble(map['quantity']),
      unitPrice: _asDouble(map['unit_price']),
      total: _asDouble(map['total']),
      status: map['status'] as String,
      note: map['note'] as String? ?? '',
      createdAt: DateTime.parse(map['created_at'] as String),
      productName: product['name'] as String? ?? 'Produk dihapus',
      productUnit: product['unit'] as String? ?? '',
    );
  }
}

double _asDouble(Object? value) => switch (value) {
  num number => number.toDouble(),
  String text => double.parse(text),
  _ => throw FormatException('Nilai angka marketplace tidak valid: $value'),
};
