import 'package:flutter_test/flutter_test.dart';
import 'package:sawitq/features/panen/models/farm_harvest_record.dart';

void main() {
  test('FarmHarvestRecord reads a multi-day period', () {
    final record = FarmHarvestRecord.fromMap({
      'id': 'harvest-1',
      'farm_id': 'farm-1',
      'harvest_date': '2026-12-10',
      'period_start_date': '2026-12-08',
      'period_end_date': '2026-12-10',
      'method': 'timbang_tph',
      'tph_name': 'TPH A',
      'weight_kg': 1250,
      'bunch_count': null,
      'share_count': null,
      'notes': null,
    });

    expect(record.periodStartDate, DateTime(2026, 12, 8));
    expect(record.periodEndDate, DateTime(2026, 12, 10));
    expect(record.date, record.periodEndDate);
  });

  test('FarmHarvestRecord treats legacy harvest date as a one-day period', () {
    final record = FarmHarvestRecord.fromMap({
      'id': 'harvest-old',
      'farm_id': 'farm-1',
      'harvest_date': '2026-12-10',
      'method': 'bagi_tandan',
      'tph_name': null,
      'weight_kg': null,
      'bunch_count': 35,
      'share_count': null,
      'notes': null,
    });

    expect(record.periodStartDate, DateTime(2026, 12, 10));
    expect(record.periodEndDate, DateTime(2026, 12, 10));
  });
}
