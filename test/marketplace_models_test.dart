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
      'stock': 1200,
      'active': true,
      'created_at': '2026-12-08T07:00:00Z',
    });

    expect(product.category, MarketplaceCategory.hasilKebun);
    expect(product.price, 2750.5);
    expect(product.stock, 1200);
    expect(product.createdAt.toUtc(), DateTime.utc(2026, 12, 8, 7));
  });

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
