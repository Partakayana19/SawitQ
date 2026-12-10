import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/marketplace_models.dart';

class MarketplaceRepository {
  MarketplaceRepository(this._client);

  final SupabaseClient _client;

  Future<List<MarketplaceProduct>> fetchProducts() async {
    final rows = await _client
        .from('products')
        .select()
        .order('created_at', ascending: false);
    return rows
        .map((row) => MarketplaceProduct.fromMap(row))
        .toList(growable: false);
  }

  Future<List<MarketplaceProduct>> fetchMyProducts(String sellerId) async {
    final rows = await _client
        .from('products')
        .select()
        .eq('seller_id', sellerId)
        .order('created_at', ascending: false);
    return rows
        .map((row) => MarketplaceProduct.fromMap(row))
        .toList(growable: false);
  }

  Future<List<MarketplaceOrder>> fetchOrders() async {
    final rows = await _client
        .from('orders')
        .select('*, product:products!orders_product_id_fkey(name, unit)')
        .order('created_at', ascending: false);
    final contactsByBuyer = <String, Map<String, dynamic>>{};
    try {
      final contacts = await _client.rpc('marketplace_seller_buyer_contacts');
      for (final contact in contacts) {
        final values = Map<String, dynamic>.from(contact);
        contactsByBuyer[values['buyer_id'] as String] = values;
      }
    } catch (_) {
      // Older Supabase deployments can continue to show orders until the
      // buyer-contact migration is applied.
    }
    return rows.map((row) {
      final order = Map<String, dynamic>.from(row);
      final contact = contactsByBuyer[order['buyer_id'] as String];
      if (contact != null) {
        order['buyer_full_name'] = contact['full_name'];
        order['buyer_organization_name'] = contact['organization_name'];
        order['buyer_phone'] = contact['phone'];
      }
      return MarketplaceOrder.fromMap(order);
    }).toList();
  }

  Future<void> saveProduct({
    String? id,
    required String sellerId,
    required String name,
    required MarketplaceCategory category,
    required String description,
    required String unit,
    required double price,
    double? originalPrice,
    String? imageUrl,
    required double stock,
    required bool active,
  }) async {
    final values = <String, dynamic>{
      'seller_id': sellerId,
      'name': name.trim(),
      'category': category.value,
      'description': description.trim(),
      'unit': unit.trim(),
      'price': price,
      'original_price': originalPrice,
      'image_url': imageUrl?.trim().isEmpty == true ? null : imageUrl?.trim(),
      'stock': stock,
      'active': active,
    };
    if (id == null) {
      await _client.from('products').insert(values);
    } else {
      await _client.from('products').update(values).eq('id', id);
    }
  }

  Future<void> deleteProduct(String id) async {
    await _client.from('products').delete().eq('id', id);
  }

  Future<void> placeOrder({
    required String productId,
    required double quantity,
    required String note,
  }) async {
    await _client.rpc(
      'marketplace_place_order',
      params: {
        'p_product_id': productId,
        'p_quantity': quantity,
        'p_note': note.trim(),
      },
    );
  }

  Future<void> setOrderStatus(String orderId, String status) async {
    await _client.rpc(
      'marketplace_set_order_status',
      params: {'p_order_id': orderId, 'p_status': status},
    );
  }
}
