import 'package:flutter_test/flutter_test.dart';
import 'package:sawitq/features/marketplace/models/marketplace_models.dart';

void main() {
  test('product parser maps category, decimal values, and timestamps', () {
    final product = MarketplaceProduct.fromMap({
      'id': 'product-1',
      'seller_id': 'seller-1',
      'name': 'TBS',
      'category': 'hasil_kebun',
      'description': 'Buah segar',
      'unit': 'kg',
      'price': '2750.50',
      'original_price': '3000',
      'image_url': 'https://example.test/tbs.jpg',
      'stock': 1200,
      'active': true,
      'created_at': '2026-12-08T07:00:00Z',
    });

    expect(product.category, MarketplaceCategory.hasilKebun);
    expect(product.price, 2750.5);
    expect(product.originalPrice, 3000);
    expect(product.imageUrl, 'https://example.test/tbs.jpg');
    expect(product.stock, 1200);
    expect(product.createdAt.toUtc(), DateTime.utc(2026, 12, 8, 7));
  });

  test(
    'product parser treats blank image and missing original price as absent',
    () {
      final product = MarketplaceProduct.fromMap({
        'id': 'product-2',
        'seller_id': 'seller-1',
        'name': 'Pupuk',
        'category': 'kebutuhan_kebun',
        'unit': 'karung',
        'price': 250000,
        'stock': 5,
        'created_at': '2026-12-08T07:00:00Z',
        'image_url': '  ',
      });

      expect(product.originalPrice, isNull);
      expect(product.imageUrl, isNull);
    },
  );

  test(
    'order parser accepts joined product details and numeric JSON values',
    () {
      final order = MarketplaceOrder.fromMap({
        'id': 'order-1',
        'product_id': 'product-1',
        'buyer_id': 'buyer-1',
        'seller_id': 'seller-1',
        'quantity': 25,
        'unit_price': '2700.00',
        'total': '67500.00',
        'status': 'pending',
        'note': '',
        'created_at': '2026-12-08T07:00:00Z',
        'product': {'name': 'TBS', 'unit': 'kg'},
      });

      expect(order.quantity, 25);
      expect(order.total, 67500);
      expect(order.productName, 'TBS');
      expect(order.productUnit, 'kg');
    },
  );

  test('order parser maps buyer organization and contact information', () {
    final order = MarketplaceOrder.fromMap({
      'id': 'order-2',
      'product_id': 'product-1',
      'buyer_id': 'buyer-1',
      'seller_id': 'seller-1',
      'quantity': 1,
      'unit_price': 1000,
      'total': 1000,
      'status': 'pending',
      'created_at': '2026-12-08T07:00:00Z',
      'buyer_full_name': 'Budi',
      'buyer_organization_name': 'Kelompok Tani Makmur',
      'buyer_phone': '0812-3456-7890',
    });

    expect(order.buyerDisplayName, 'Kelompok Tani Makmur');
    expect(order.buyerName, 'Budi');
    expect(order.buyerWhatsAppDigits, '6281234567890');
  });

  test(
    'WhatsApp phone normalizer accepts Indonesian and international forms',
    () {
      expect(normalizeWhatsAppPhone('0812 3456 7890'), '6281234567890');
      expect(normalizeWhatsAppPhone('+62 812-3456-7890'), '6281234567890');
      expect(normalizeWhatsAppPhone('0081 234 567 890'), '81234567890');
      expect(normalizeWhatsAppPhone('not a number'), isNull);
    },
  );

  test(
    'order parser remains usable if joined product details are unavailable',
    () {
      final order = MarketplaceOrder.fromMap({
        'id': 'order-1',
        'product_id': 'product-1',
        'buyer_id': 'buyer-1',
        'seller_id': 'seller-1',
        'quantity': '1.50',
        'unit_price': '4000',
        'total': '6000',
        'status': 'accepted',
        'created_at': '2026-12-08T07:00:00Z',
      });

      expect(order.productName, 'Produk dihapus');
      expect(order.quantity, 1.5);
    },
  );
}
