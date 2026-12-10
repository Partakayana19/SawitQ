import 'package:flutter_test/flutter_test.dart';
import 'package:sawitq/features/farms/models/palm_farm.dart';
import 'package:sawitq/features/fertilizer/models/fertilizer_guide.dart';

void main() {
  group('Fertilizer guide parsing', () {
    test('parses age band and preserves open-ended upper age', () {
      final band = FertilizerGuideAgeBand.fromMap({
        'id': 'band-older',
        'soil_type': 'peat',
        'age_band': '>20',
        'min_age_years': 21,
        'max_age_years': null,
        'annual_total_kg': 10.05,
      });

      expect(band.soilType, 'peat');
      expect(band.minAgeYears, 21);
      expect(band.maxAgeYears, isNull);
      expect(band.annualTotalKg, 10.05);
      expect(band.containsAge(21), isTrue);
      expect(band.containsAge(80), isTrue);
    });

    test('parses semester per-palm fertilizer rates', () {
      final rate = FertilizerGuideRate.fromMap({
        'id': 'rate-1',
        'age_band_id': 'band-1',
        'fertilizer_code': 'UREA',
        'fertilizer_name': 'Urea',
        'semester_1_kg_per_palm': 1.25,
        'semester_2_kg_per_palm': 1.5,
      });

      expect(rate.fertilizerCode, 'UREA');
      expect(rate.semester1KgPerPalm, 1.25);
      expect(rate.semester2KgPerPalm, 1.5);
    });
  });

  group('Fertilizer dosage calculation', () {
    final bands = [
      _band(id: '3-4', label: '3-4', min: 3, max: 4, annual: 8.85),
      _band(id: '5-8', label: '5-8', min: 5, max: 8, annual: 9.88),
      _band(id: 'older', label: '>20', min: 21, max: null, annual: 8.83),
    ];
    final rates = [
      _rate(band: '3-4', code: 'UREA', first: 1.25, second: 1.25),
      _rate(band: '3-4', code: 'MOP', first: 1.25, second: 1.25),
      _rate(band: '5-8', code: 'UREA', first: 1.25, second: 1.5),
      _rate(band: 'older', code: 'UREA', first: 1.25, second: 1.25),
    ];

    test(
      'assigns inclusive bands, excludes immature palms, and scales both semesters',
      () {
        final result = FertilizerDoseCalculator.calculate(
          cohorts: const [
            FertilizerPalmCohort(ageYears: 2, count: 7),
            FertilizerPalmCohort(ageYears: 3, count: 10),
            FertilizerPalmCohort(ageYears: 4, count: 5),
            FertilizerPalmCohort(ageYears: 8, count: 2),
            FertilizerPalmCohort(ageYears: 21, count: 4),
          ],
          ageBands: bands,
          rates: rates,
        );

        expect(result.immaturePalmCount, 7);
        expect(result.unmatchedPalmCount, 0);
        expect(result.includedPalmCount, 21);
        expect(result.groups.map((group) => group.palmCount), [15, 2, 4]);

        final youngUrea = result.groups.first.lines.first;
        expect(youngUrea.semester1TotalKg, 18.75);
        expect(youngUrea.semester2TotalKg, 18.75);
        expect(youngUrea.annualTotalKg, 37.5);
        expect(result.groups.first.calculatedAnnualTotalKg, 75);
      },
    );

    test('counts mature cohorts outside configured bands as unmatched', () {
      final result = FertilizerDoseCalculator.calculate(
        cohorts: const [
          FertilizerPalmCohort(ageYears: 9, count: 3),
          FertilizerPalmCohort(ageYears: 20, count: 2),
        ],
        ageBands: bands,
        rates: rates,
      );

      expect(result.groups, isEmpty);
      expect(result.unmatchedPalmCount, 5);
      expect(result.excludedPalmCount, 5);
    });

    test('zero and negative counts do not contribute to estimates', () {
      final result = FertilizerDoseCalculator.calculate(
        cohorts: const [
          FertilizerPalmCohort(ageYears: 3, count: 0),
          FertilizerPalmCohort(ageYears: 3, count: -2),
        ],
        ageBands: bands,
        rates: rates,
      );

      expect(result.includedPalmCount, 0);
      expect(result.groups, isEmpty);
    });
  });

  group('Farm fertilizer estimates', () {
    final farm = PalmFarm(
      id: 'farm-1',
      ownerId: 'owner-1',
      name: 'Kebun Uji',
      areaHectares: 2,
      address: 'Desa Uji',
      bmkgAdm4Code: null,
      bmkgLocationLabel: null,
      soilType: 'mineral',
      plantingYear: 2010,
      normalCount: 240,
      abnormalCount: 4,
      sisipanCount: 8,
      sawitJantanCount: 2,
      createdAt: DateTime(2020),
    );
    final ageBands = [
      _band(id: '3-4', label: '3-4', min: 3, max: 4, annual: 1),
      _band(id: '5-8', label: '5-8', min: 5, max: 8, annual: 1),
      _band(id: '16-20', label: '16-20', min: 16, max: 20, annual: 1),
    ];
    final rates = [
      _rate(band: '3-4', code: 'UREA', first: 0.25, second: 0.25),
      _rate(band: '5-8', code: 'UREA', first: 0.4, second: 0.6),
      _rate(band: '16-20', code: 'UREA', first: 0.5, second: 0.5),
    ];
    final batches = [
      FarmSisipanBatch(
        id: 'batch-1',
        farmId: 'farm-1',
        plantedYear: 2023,
        count: 8,
      ),
    ];

    test(
      'calculates immediately from changed palm count and planting year',
      () {
        final result = FertilizerDoseCalculator.calculateForFarm(
          farm: farm,
          sisipanBatches: batches,
          normalPalmCount: 300,
          plantingYear: 2018,
          calculationYear: 2026,
          ageBands: ageBands,
          rates: rates,
        );

        expect(result.dose.groups.map((group) => group.ageBand.ageBand), [
          '3-4',
          '5-8',
        ]);
        expect(result.dose.includedPalmCount, 308);
        expect(result.dose.calculatedAnnualTotalKg, 304);
        expect(result.totalExcludedCount, 6);
      },
    );

    test('counts normal palms without a planting year as excluded', () {
      final result = FertilizerDoseCalculator.calculateForFarm(
        farm: farm,
        sisipanBatches: batches,
        normalPalmCount: 240,
        plantingYear: null,
        calculationYear: 2026,
        ageBands: ageBands,
        rates: rates,
      );

      expect(result.missingMainAgeCount, 240);
      expect(result.dose.includedPalmCount, 8);
      expect(result.totalExcludedCount, 246);
    });
  });
}

FertilizerGuideAgeBand _band({
  required String id,
  required String label,
  required int min,
  required int? max,
  required double annual,
}) => FertilizerGuideAgeBand(
  id: id,
  soilType: 'mineral',
  ageBand: label,
  minAgeYears: min,
  maxAgeYears: max,
  annualTotalKg: annual,
);

FertilizerGuideRate _rate({
  required String band,
  required String code,
  required double first,
  required double second,
}) => FertilizerGuideRate(
  id: '$band-$code',
  ageBandId: band,
  fertilizerCode: code,
  fertilizerName: code,
  semester1KgPerPalm: first,
  semester2KgPerPalm: second,
);
