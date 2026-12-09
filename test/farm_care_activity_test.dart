import 'package:flutter_test/flutter_test.dart';
import 'package:sawitq/features/perawatan/models/farm_care_activity.dart';

void main() {
  test('FarmCareActivity membaca jenis perawatan manual', () {
    final activity = FarmCareActivity.fromMap({
      'id': 'care-1',
      'farm_id': 'farm-1',
      'activity_type': 'lainnya',
      'custom_activity_name': 'Pengendalian hama tikus',
      'activity_date': '2026-12-08',
      'status': 'direncanakan',
      'product_name': null,
      'quantity': null,
      'dose_per_palm': 0.125,
      'unit': null,
      'cost': 0,
      'notes': null,
    });

    expect(activity.type, FarmCareType.lainnya);
    expect(activity.customActivityName, 'Pengendalian hama tikus');
    expect(activity.dosePerPalm, 0.125);
  });

  test('FarmCareType mendukung pruning', () {
    expect(FarmCareType.fromDatabaseValue('pruning'), FarmCareType.pruning);
    expect(FarmCareType.pruning.label, 'Pruning');
  });
}
