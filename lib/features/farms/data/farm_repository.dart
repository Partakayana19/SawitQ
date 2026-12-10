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
    required String? bmkgAdm4Code,
    required String? bmkgLocationLabel,
    required String? memberId,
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
        'p_bmkg_adm4_code': bmkgAdm4Code,
        'p_bmkg_location_label': bmkgLocationLabel,
        'p_member_id': memberId,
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
    required String? bmkgAdm4Code,
    required String? bmkgLocationLabel,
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
          'bmkg_adm4_code': bmkgAdm4Code,
          'bmkg_location_label': bmkgLocationLabel,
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
    final documents = await _client
        .from('farm_documents')
        .select('storage_path, storage_paths')
        .eq('farm_id', farmId);
    final paths = documents.expand((row) {
      final pagePaths = row['storage_paths'] as List<dynamic>?;
      return pagePaths == null || pagePaths.isEmpty
          ? [row['storage_path'] as String]
          : pagePaths.cast<String>();
    }).toList();
    if (paths.isNotEmpty) {
      await _client.storage.from('farm-private-documents').remove(paths);
    }
    await _client.from('farms').delete().eq('id', farmId);
  }

  Future<void> updateFarmBoundary({
    required String farmId,
    required Map<String, dynamic> boundaryGeoJson,
    required double latitude,
    required double longitude,
    required double measuredAreaHectares,
    required String method,
  }) async {
    await _client
        .from('farms')
        .update({
          'boundary_geojson': boundaryGeoJson,
          'location_latitude': latitude,
          'location_longitude': longitude,
          'measured_area_hectares': measuredAreaHectares,
          'area_measurement_method': method,
        })
        .eq('id', farmId);
  }
}
