import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/farm_harvest_record.dart';

class FarmHarvestRepository {
  FarmHarvestRepository(this._client);

  final SupabaseClient _client;

  Future<List<FarmHarvestRecord>> fetchForFarm(String farmId) async {
    final rows = await _client
        .from('farm_harvest_records')
        .select()
        .eq('farm_id', farmId)
        .order('harvest_date', ascending: false);
    return rows
        .map((row) => FarmHarvestRecord.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<List<FarmHarvestRecord>> fetchForFarms(List<String> farmIds) async {
    if (farmIds.isEmpty) return const [];
    final rows = await _client
        .from('farm_harvest_records')
        .select()
        .inFilter('farm_id', farmIds)
        .order('harvest_date', ascending: false);
    return rows
        .map((row) => FarmHarvestRecord.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<void> create({
    required String farmId,
    required DateTime periodStartDate,
    required DateTime periodEndDate,
    required FarmHarvestMethod method,
    required String? tphName,
    required double? weightKg,
    required int? bunchCount,
    required int? shareCount,
    required String? notes,
  }) async {
    await _client.from('farm_harvest_records').insert({
      'farm_id': farmId,
      'harvest_date': _dateOnly(periodEndDate),
      'period_start_date': _dateOnly(periodStartDate),
      'period_end_date': _dateOnly(periodEndDate),
      'method': method.databaseValue,
      'tph_name': tphName,
      'weight_kg': weightKg,
      'bunch_count': bunchCount,
      'share_count': shareCount,
      'notes': notes,
    });
  }

  Future<void> update({
    required String recordId,
    required DateTime periodStartDate,
    required DateTime periodEndDate,
    required FarmHarvestMethod method,
    required String? tphName,
    required double? weightKg,
    required int? bunchCount,
    required int? shareCount,
    required String? notes,
  }) async {
    await _client
        .from('farm_harvest_records')
        .update({
          'harvest_date': _dateOnly(periodEndDate),
          'period_start_date': _dateOnly(periodStartDate),
          'period_end_date': _dateOnly(periodEndDate),
          'method': method.databaseValue,
          'tph_name': tphName,
          'weight_kg': weightKg,
          'bunch_count': bunchCount,
          'share_count': shareCount,
          'notes': notes,
        })
        .eq('id', recordId);
  }

  Future<void> delete(String recordId) async {
    await _client.from('farm_harvest_records').delete().eq('id', recordId);
  }

  String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
