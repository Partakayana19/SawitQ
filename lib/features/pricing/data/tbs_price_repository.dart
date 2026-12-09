import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/tbs_price.dart';

class TbsPriceRepository {
  TbsPriceRepository(this._client);

  final SupabaseClient _client;

  Future<List<TbsPrice>> fetchLatest() async {
    final rows = await _client
        .from('tbs_prices')
        .select()
        .order('effective_date', ascending: false)
        .order('created_at', ascending: false);
    return rows.map((row) => TbsPrice.fromMap(row)).toList(growable: false);
  }

  Future<void> save({
    String? id,
    required TbsPriceSource source,
    required double pricePerKg,
    required String region,
    required DateTime effectiveDate,
    required String note,
  }) async {
    final values = <String, dynamic>{
      'source': source.value,
      'price_per_kg': pricePerKg,
      'region': region.trim(),
      'effective_date': _dateOnly(effectiveDate),
      'note': note.trim(),
    };
    if (id == null) {
      await _client.from('tbs_prices').insert(values);
    } else {
      await _client.from('tbs_prices').update(values).eq('id', id);
    }
  }

  Future<void> delete(String id) async {
    await _client.from('tbs_prices').delete().eq('id', id);
  }

  String _dateOnly(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';
}
