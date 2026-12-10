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
    this.originalPrice,
    this.imageUrl,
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
  final double? originalPrice;
  final String? imageUrl;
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
        originalPrice: map['original_price'] == null
            ? null
            : _asDouble(map['original_price']),
        imageUrl: (map['image_url'] as String?)?.trim().isEmpty == true
            ? null
            : map['image_url'] as String?,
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
    this.buyerName,
    this.buyerOrganizationName,
    this.buyerPhone,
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
  final String? buyerName;
  final String? buyerOrganizationName;
  final String? buyerPhone;

  String get buyerDisplayName =>
      (buyerOrganizationName?.trim().isNotEmpty ?? false)
      ? buyerOrganizationName!.trim()
      : (buyerName?.trim().isNotEmpty ?? false)
      ? buyerName!.trim()
      : 'Pembeli';

  String? get buyerWhatsAppDigits => normalizeWhatsAppPhone(buyerPhone);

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
      buyerName: map['buyer_full_name'] as String?,
      buyerOrganizationName: map['buyer_organization_name'] as String?,
      buyerPhone: map['buyer_phone'] as String?,
    );
  }
}

double _asDouble(Object? value) => switch (value) {
  num number => number.toDouble(),
  String text => double.parse(text),
  _ => throw FormatException('Nilai angka marketplace tidak valid: $value'),
};

String? normalizeWhatsAppPhone(String? phone) {
  var digits = (phone ?? '').replaceAll(RegExp(r'\D'), '');
  if (digits.startsWith('00')) {
    digits = digits.substring(2);
  } else if (digits.startsWith('0')) {
    digits = '62${digits.substring(1)}';
  } else if (digits.startsWith('8')) {
    digits = '62$digits';
  }
  return digits.length >= 9 && digits.length <= 15 ? digits : null;
}
