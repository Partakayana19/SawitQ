import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/palm_farm.dart';

class FarmRepository {
  FarmRepository(this._client);

  final SupabaseClient _client;

  Future<List<PalmFarm>> fetchForOwner(String ownerId) async {
    final rows = await _client
        .from('farms')
        .select()
        .eq('owner_id', ownerId)
        .order('created_at', ascending: false);
    return rows
        .map((row) => PalmFarm.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<void> createFarm({
    required String name,
    required double areaHectares,
    required String address,
    required String soilType,
    required int plantingYear,
    required int normalCount,
    required int abnormalCount,
    required int sawitJantanCount,
    required List<Map<String, int>> sisipanBatches,
  }) async {
    await _client.rpc(
      'create_farm_with_sisipan_and_soil',
      params: {
        'p_name': name,
        'p_area_hectares': areaHectares,
        'p_address': address,
        'p_soil_type': soilType,
        'p_planting_year': plantingYear,
        'p_normal_count': normalCount,
        'p_abnormal_count': abnormalCount,
        'p_sawit_jantan_count': sawitJantanCount,
        'p_sisipan_batches': sisipanBatches,
      },
    );
  }

  Future<PalmFarm> fetchById(String farmId) async {
    final row = await _client.from('farms').select().eq('id', farmId).single();
    return PalmFarm.fromMap(Map<String, dynamic>.from(row));
  }

  Future<void> updatePlantingYear(String farmId, int plantingYear) async {
    await _client
        .from('farms')
        .update({'planting_year': plantingYear})
        .eq('id', farmId);
  }

  Future<void> updateFarm({
    required String farmId,
    required String name,
    required double areaHectares,
    required String address,
    required String soilType,
    required int plantingYear,
    required int normalCount,
    required int abnormalCount,
    required int sawitJantanCount,
  }) async {
    await _client
        .from('farms')
        .update({
          'name': name,
          'area_hectares': areaHectares,
          'address': address,
          'soil_type': soilType,
          'planting_year': plantingYear,
          'normal_count': normalCount,
          'abnormal_count': abnormalCount,
          'sawit_jantan_count': sawitJantanCount,
        })
        .eq('id', farmId);
  }

  Future<List<FarmSisipanBatch>> fetchSisipanBatches(String farmId) async {
    final rows = await _client
        .from('farm_sisipan_batches')
        .select()
        .eq('farm_id', farmId)
        .order('planted_year', ascending: false);
    return rows
        .map((row) => FarmSisipanBatch.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<void> addSisipanBatch({
    required String farmId,
    required int plantedYear,
    required int count,
  }) async {
    await _client.from('farm_sisipan_batches').insert({
      'farm_id': farmId,
      'planted_year': plantedYear,
      'count': count,
    });
  }

  Future<void> updateSisipanBatch({
    required String batchId,
    required int plantedYear,
    required int count,
  }) async {
    await _client
        .from('farm_sisipan_batches')
        .update({'planted_year': plantedYear, 'count': count})
        .eq('id', batchId);
  }

  Future<void> deleteSisipanBatch(String batchId) async {
    await _client.from('farm_sisipan_batches').delete().eq('id', batchId);
  }

  Future<void> deleteFarm(String farmId) async {
    await _client.from('farms').delete().eq('id', farmId);
  }
}
