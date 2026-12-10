import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/farm_care_activity.dart';

class FarmCareRepository {
  FarmCareRepository(this._client);

  final SupabaseClient _client;

  Future<List<FarmCareActivity>> fetchForFarm(String farmId) async {
    final rows = await _client
        .from('farm_care_activities')
        .select()
        .eq('farm_id', farmId)
        .order('activity_date', ascending: false);
    return rows
        .map((row) => FarmCareActivity.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<List<FarmCareActivity>> fetchForFarms(List<String> farmIds) async {
    if (farmIds.isEmpty) return const [];
    final rows = await _client
        .from('farm_care_activities')
        .select()
        .inFilter('farm_id', farmIds)
        .order('activity_date', ascending: false);
    return rows
        .map((row) => FarmCareActivity.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<Map<String, FarmCarePeriodSummary>> fetchCompletionSummaryForFarms({
    required List<String> farmIds,
    required DateTime referenceDate,
  }) async {
    if (farmIds.isEmpty) return const {};
    final yearStart = DateTime(referenceDate.year);
    final nextYearStart = DateTime(referenceDate.year + 1);
    final rows = await _client
        .from('farm_care_activities')
        .select('farm_id, completed_at')
        .inFilter('farm_id', farmIds)
        .eq('status', 'selesai')
        .gte('completed_at', _dateOnly(yearStart))
        .lt('completed_at', _dateOnly(nextYearStart));

    final summaries = <String, FarmCarePeriodSummary>{};
    for (final row in rows) {
      final farmId = row['farm_id'] as String;
      final completedAt = DateTime.parse(row['completed_at'] as String);
      final current = summaries[farmId] ?? const FarmCarePeriodSummary();
      summaries[farmId] = FarmCarePeriodSummary(
        monthlyCount:
            current.monthlyCount +
            (completedAt.year == referenceDate.year &&
                    completedAt.month == referenceDate.month
                ? 1
                : 0),
        yearlyCount: current.yearlyCount + 1,
      );
    }
    return summaries;
  }

  Future<void> create({
    required String farmId,
    required FarmCareType type,
    required DateTime date,
    required String? productName,
    required String? customActivityName,
    required double? quantity,
    required double? dosePerPalm,
    required String? unit,
    required double cost,
    required String? notes,
  }) async {
    final payload = <String, dynamic>{
      'farm_id': farmId,
      'activity_type': type.databaseValue,
      'activity_date': _dateOnly(date),
      'status': 'selesai',
      'completed_at': _dateOnly(date),
      'product_name': productName,
      'quantity': quantity,
      'actual_quantity': quantity,
      'unit': unit,
      'cost': cost,
      'actual_cost': cost,
      'notes': notes,
      'completion_notes': notes,
    };
    if (dosePerPalm != null) {
      payload['dose_per_palm'] = dosePerPalm;
    }
    if (customActivityName != null) {
      payload['custom_activity_name'] = customActivityName;
    }
    await _client.from('farm_care_activities').insert(payload);
  }

  Future<void> markComplete({
    required String activityId,
    required DateTime completedAt,
    required double? actualQuantity,
    required double? actualCost,
    required String? completionNotes,
  }) async {
    await _client
        .from('farm_care_activities')
        .update({
          'status': 'selesai',
          'completed_at': _dateOnly(completedAt),
          'actual_quantity': actualQuantity,
          'actual_cost': actualCost,
          'completion_notes': completionNotes,
        })
        .eq('id', activityId);
  }

  Future<void> update({
    required String activityId,
    required FarmCareType type,
    required bool clearCustomActivityName,
    required DateTime date,
    required String? productName,
    required String? customActivityName,
    required bool isCompleted,
    required double? quantity,
    required double? dosePerPalm,
    required bool includeDosePerPalm,
    required String? unit,
    required double cost,
    required String? notes,
  }) async {
    final payload = <String, dynamic>{
      'activity_type': type.databaseValue,
      'activity_date': _dateOnly(date),
      'product_name': productName,
      'quantity': quantity,
      'unit': unit,
      'cost': cost,
      'notes': notes,
    };
    if (isCompleted) {
      payload.addAll({
        'completed_at': _dateOnly(date),
        'actual_quantity': quantity,
        'actual_cost': cost,
        'completion_notes': notes,
      });
    }
    if (dosePerPalm != null || includeDosePerPalm) {
      payload['dose_per_palm'] = dosePerPalm;
    }
    if (customActivityName != null || clearCustomActivityName) {
      payload['custom_activity_name'] = customActivityName;
    }
    await _client
        .from('farm_care_activities')
        .update(payload)
        .eq('id', activityId);
  }

  Future<void> delete(String activityId) async {
    await _client.from('farm_care_activities').delete().eq('id', activityId);
  }

  String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

class FarmCarePeriodSummary {
  const FarmCarePeriodSummary({this.monthlyCount = 0, this.yearlyCount = 0});

  final int monthlyCount;
  final int yearlyCount;
}
