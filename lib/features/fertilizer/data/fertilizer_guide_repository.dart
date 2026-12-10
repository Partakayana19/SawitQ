import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/fertilizer_guide.dart';

class FertilizerGuideData {
  const FertilizerGuideData({required this.ageBands, required this.rates});

  final List<FertilizerGuideAgeBand> ageBands;
  final List<FertilizerGuideRate> rates;
}

/// Read-only access to the seeded fertilizer reference rows and farm batches.
class FertilizerGuideRepository {
  FertilizerGuideRepository(this._client);

  final SupabaseClient _client;

  Future<FertilizerGuideData> fetchGuide(String soilType) async {
    final bandRows = await _client
        .from('fertilizer_guide_age_bands')
        .select()
        .eq('soil_type', soilType)
        .order('min_age_years');
    final ageBands = bandRows
        .map(
          (row) =>
              FertilizerGuideAgeBand.fromMap(Map<String, dynamic>.from(row)),
        )
        .toList();
    if (ageBands.isEmpty) {
      return FertilizerGuideData(ageBands: ageBands, rates: const []);
    }

    final rateRows = await _client
        .from('fertilizer_guide_rates')
        .select()
        .inFilter('age_band_id', ageBands.map((band) => band.id).toList());
    final rates =
        rateRows
            .map(
              (row) =>
                  FertilizerGuideRate.fromMap(Map<String, dynamic>.from(row)),
            )
            .toList()
          ..sort((left, right) {
            final bandOrder = ageBands
                .indexWhere((band) => band.id == left.ageBandId)
                .compareTo(
                  ageBands.indexWhere((band) => band.id == right.ageBandId),
                );
            if (bandOrder != 0) return bandOrder;
            return _fertilizerOrder(
              left.fertilizerCode,
            ).compareTo(_fertilizerOrder(right.fertilizerCode));
          });
    return FertilizerGuideData(ageBands: ageBands, rates: rates);
  }

  Future<Map<String, FertilizerGuideData>> fetchAllGuides() async {
    final results = await Future.wait([
      fetchGuide('mineral'),
      fetchGuide('peat'),
    ]);
    return {'mineral': results[0], 'peat': results[1]};
  }

  Future<List<Map<String, dynamic>>> fetchSisipanBatches(String farmId) async {
    final rows = await _client
        .from('farm_sisipan_batches')
        .select('planted_year, count')
        .eq('farm_id', farmId)
        .order('planted_year', ascending: false);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  int _fertilizerOrder(String code) => const [
    'UREA',
    'TSP',
    'RP',
    'MOP',
    'DOLOMIT',
    'BORAX',
    'CASO4',
    'ZNSO4',
  ].indexOf(code);
}
