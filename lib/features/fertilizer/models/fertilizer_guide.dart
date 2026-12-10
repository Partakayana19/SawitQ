import '../../farms/models/palm_farm.dart';

/// A reference age band and its printed annual total from the source guide.
class FertilizerGuideAgeBand {
  const FertilizerGuideAgeBand({
    required this.id,
    required this.soilType,
    required this.ageBand,
    required this.minAgeYears,
    required this.maxAgeYears,
    required this.annualTotalKg,
  });

  final String id;
  final String soilType;
  final String ageBand;
  final int minAgeYears;
  final int? maxAgeYears;
  final double annualTotalKg;

  bool containsAge(int ageYears) =>
      ageYears >= minAgeYears &&
      (maxAgeYears == null || ageYears <= maxAgeYears!);

  factory FertilizerGuideAgeBand.fromMap(Map<String, dynamic> map) =>
      FertilizerGuideAgeBand(
        id: map['id'] as String,
        soilType: map['soil_type'] as String,
        ageBand: map['age_band'] as String,
        minAgeYears: (map['min_age_years'] as num).toInt(),
        maxAgeYears: (map['max_age_years'] as num?)?.toInt(),
        annualTotalKg: (map['annual_total_kg'] as num).toDouble(),
      );
}

/// Per-palm dose in kilograms for each semester.
class FertilizerGuideRate {
  const FertilizerGuideRate({
    required this.id,
    required this.ageBandId,
    required this.fertilizerCode,
    required this.fertilizerName,
    required this.semester1KgPerPalm,
    required this.semester2KgPerPalm,
  });

  final String id;
  final String ageBandId;
  final String fertilizerCode;
  final String fertilizerName;
  final double semester1KgPerPalm;
  final double semester2KgPerPalm;

  factory FertilizerGuideRate.fromMap(Map<String, dynamic> map) =>
      FertilizerGuideRate(
        id: map['id'] as String,
        ageBandId: map['age_band_id'] as String,
        fertilizerCode: map['fertilizer_code'] as String,
        fertilizerName: map['fertilizer_name'] as String,
        semester1KgPerPalm: (map['semester_1_kg_per_palm'] as num).toDouble(),
        semester2KgPerPalm: (map['semester_2_kg_per_palm'] as num).toDouble(),
      );
}

/// A cohort of palms of the same age, such as the main planting or a sisipan batch.
class FertilizerPalmCohort {
  const FertilizerPalmCohort({required this.ageYears, required this.count});

  final int ageYears;
  final int count;
}

class FertilizerDoseLine {
  const FertilizerDoseLine({
    required this.rate,
    required this.semester1TotalKg,
    required this.semester2TotalKg,
  });

  final FertilizerGuideRate rate;
  final double semester1TotalKg;
  final double semester2TotalKg;

  double get annualTotalKg => semester1TotalKg + semester2TotalKg;
}

class FertilizerDoseGroup {
  const FertilizerDoseGroup({
    required this.ageBand,
    required this.palmCount,
    required this.lines,
  });

  final FertilizerGuideAgeBand ageBand;
  final int palmCount;
  final List<FertilizerDoseLine> lines;

  double get semester1TotalKg =>
      lines.fold(0, (total, line) => total + line.semester1TotalKg);

  double get semester2TotalKg =>
      lines.fold(0, (total, line) => total + line.semester2TotalKg);

  /// Calculated from the semester rates, which can differ from the printed
  /// annual total in the source handout because of its rounding/transcription.
  double get calculatedAnnualTotalKg => semester1TotalKg + semester2TotalKg;
}

class FertilizerDoseCalculation {
  const FertilizerDoseCalculation({
    required this.groups,
    required this.immaturePalmCount,
    required this.unmatchedPalmCount,
  });

  final List<FertilizerDoseGroup> groups;
  final int immaturePalmCount;
  final int unmatchedPalmCount;

  int get includedPalmCount =>
      groups.fold(0, (total, group) => total + group.palmCount);

  int get excludedPalmCount => immaturePalmCount + unmatchedPalmCount;

  double get calculatedAnnualTotalKg =>
      groups.fold(0, (total, group) => total + group.calculatedAnnualTotalKg);
}

class FertilizerFarmDoseCalculation {
  const FertilizerFarmDoseCalculation({
    required this.dose,
    required this.missingMainAgeCount,
    required this.legacySisipanCount,
    required this.abnormalPalmCount,
    required this.malePalmCount,
  });

  final FertilizerDoseCalculation dose;
  final int missingMainAgeCount;
  final int legacySisipanCount;
  final int abnormalPalmCount;
  final int malePalmCount;

  int get totalExcludedCount =>
      dose.excludedPalmCount +
      missingMainAgeCount +
      legacySisipanCount +
      abnormalPalmCount +
      malePalmCount;
}

abstract final class FertilizerDoseCalculator {
  /// Assigns only age-3+ cohorts to inclusive age bands and multiplies each
  /// per-palm semester rate by the matching number of palms.
  static FertilizerDoseCalculation calculate({
    required Iterable<FertilizerPalmCohort> cohorts,
    required List<FertilizerGuideAgeBand> ageBands,
    required List<FertilizerGuideRate> rates,
  }) {
    final countsByBand = <String, int>{};
    var immatureCount = 0;
    var unmatchedCount = 0;

    for (final cohort in cohorts) {
      if (cohort.count <= 0) continue;
      if (cohort.ageYears < 3) {
        immatureCount += cohort.count;
        continue;
      }
      FertilizerGuideAgeBand? matchingBand;
      for (final band in ageBands) {
        if (band.containsAge(cohort.ageYears)) {
          matchingBand = band;
          break;
        }
      }
      if (matchingBand == null) {
        unmatchedCount += cohort.count;
      } else {
        countsByBand.update(
          matchingBand.id,
          (count) => count + cohort.count,
          ifAbsent: () => cohort.count,
        );
      }
    }

    final groups = <FertilizerDoseGroup>[];
    for (final band in ageBands) {
      final palmCount = countsByBand[band.id] ?? 0;
      if (palmCount == 0) continue;
      final bandRates = rates
          .where((rate) => rate.ageBandId == band.id)
          .toList();
      final lines = bandRates
          .map(
            (rate) => FertilizerDoseLine(
              rate: rate,
              semester1TotalKg: rate.semester1KgPerPalm * palmCount,
              semester2TotalKg: rate.semester2KgPerPalm * palmCount,
            ),
          )
          .toList();
      groups.add(
        FertilizerDoseGroup(ageBand: band, palmCount: palmCount, lines: lines),
      );
    }

    return FertilizerDoseCalculation(
      groups: groups,
      immaturePalmCount: immatureCount,
      unmatchedPalmCount: unmatchedCount,
    );
  }

  /// Builds age cohorts from the farm's planted palms and sisipan batches,
  /// then applies the same mineral/peat guide rates used by the guide page.
  static FertilizerFarmDoseCalculation calculateForFarm({
    required PalmFarm farm,
    required Iterable<FarmSisipanBatch> sisipanBatches,
    required int normalPalmCount,
    required int? plantingYear,
    required int calculationYear,
    required List<FertilizerGuideAgeBand> ageBands,
    required List<FertilizerGuideRate> rates,
  }) {
    final safeNormalPalmCount = normalPalmCount < 0 ? 0 : normalPalmCount;
    final cohorts = <FertilizerPalmCohort>[];
    final missingMainAgeCount = plantingYear == null ? safeNormalPalmCount : 0;
    if (plantingYear != null) {
      cohorts.add(
        FertilizerPalmCohort(
          ageYears: calculationYear - plantingYear,
          count: safeNormalPalmCount,
        ),
      );
    }

    var batchCount = 0;
    for (final batch in sisipanBatches) {
      batchCount += batch.count;
      cohorts.add(
        FertilizerPalmCohort(
          ageYears: calculationYear - batch.plantedYear,
          count: batch.count,
        ),
      );
    }

    final legacySisipanCount = (farm.sisipanCount - batchCount)
        .clamp(0, farm.sisipanCount)
        .toInt();
    return FertilizerFarmDoseCalculation(
      dose: calculate(cohorts: cohorts, ageBands: ageBands, rates: rates),
      missingMainAgeCount: missingMainAgeCount,
      legacySisipanCount: legacySisipanCount,
      abnormalPalmCount: farm.abnormalCount,
      malePalmCount: farm.sawitJantanCount,
    );
  }
}
