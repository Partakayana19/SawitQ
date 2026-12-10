import 'package:flutter_test/flutter_test.dart';
import 'package:sawitq/features/panen/models/farm_harvest_record.dart';
import 'package:sawitq/features/panen/services/harvest_period_report_service.dart';

void main() {
  final weighed = FarmHarvestRecord(
    id: 'weighed-1',
    farmId: 'farm-1',
    periodStartDate: DateTime(2026, 4, 1),
    periodEndDate: DateTime(2026, 4, 7),
    method: FarmHarvestMethod.timbangTph,
    tphName: 'TPH 2',
    weightKg: 1250.5,
    bunchCount: 30,
    shareCount: null,
    notes: null,
  );
  final secondWeighed = FarmHarvestRecord(
    id: 'weighed-2',
    farmId: 'farm-1',
    periodStartDate: DateTime(2026, 4, 8),
    periodEndDate: DateTime(2026, 4, 8),
    method: FarmHarvestMethod.timbangTph,
    tphName: 'TPH 3',
    weightKg: 400,
    bunchCount: 20,
    shareCount: null,
    notes: null,
  );
  final notWeighed = FarmHarvestRecord(
    id: 'unweighed-1',
    farmId: 'farm-1',
    periodStartDate: DateTime(2026, 4, 8),
    periodEndDate: DateTime(2026, 4, 8),
    method: FarmHarvestMethod.bagiTandan,
    tphName: null,
    weightKg: null,
    bunchCount: 15,
    shareCount: null,
    notes: null,
  );

  test('total laporan hanya menjumlahkan catatan yang ditimbang', () {
    expect(
      HarvestPeriodReportService.totalWeightKg([weighed, notWeighed]),
      1250.5,
    );
    expect(HarvestPeriodReportService.weighedRecords([weighed, notWeighed]), [
      weighed,
    ]);
    expect(
      HarvestPeriodReportService.totalBunches([
        weighed,
        secondWeighed,
        notWeighed,
      ]),
      50,
    );
    expect(
      HarvestPeriodReportService.averageBunchWeightKg([
        weighed,
        secondWeighed,
        notWeighed,
      ]),
      closeTo(33.01, 0.001),
    );
  });

  test('membuat berkas PDF laporan periode', () async {
    final bytes = await HarvestPeriodReportService.buildPdf(
      periodLabel: 'Bulan ini',
      records: [weighed, notWeighed],
      farmNames: const {'farm-1': 'Kebun Utama'},
    );

    expect(bytes.length, greaterThan(100));
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    expect(
      HarvestPeriodReportService.fileName('Bulan ini'),
      'laporan-timbang-bulan-ini.pdf',
    );
  });
}
