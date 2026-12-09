import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../theme/sawitq_theme.dart';
import '../../farms/models/palm_farm.dart';
import '../../shared/utils/number_format.dart';
import '../data/fertilizer_guide_repository.dart';
import '../models/fertilizer_guide.dart';

class FertilizerCalculatorPage extends StatefulWidget {
  const FertilizerCalculatorPage({required this.farm, super.key});

  final PalmFarm farm;

  @override
  State<FertilizerCalculatorPage> createState() =>
      _FertilizerCalculatorPageState();
}

class _FertilizerCalculatorPageState extends State<FertilizerCalculatorPage> {
  late Future<_CalculatorData> _dataFuture;

  String get _soilType => widget.farm.soilType;

  @override
  void initState() {
    super.initState();
    _dataFuture = _loadData();
  }

  Future<_CalculatorData> _loadData() async {
    final repository = FertilizerGuideRepository(Supabase.instance.client);
    final results = await Future.wait([
      repository.fetchGuide(_soilType),
      repository.fetchSisipanBatches(widget.farm.id),
    ]);
    final guide = results[0] as FertilizerGuideData;
    final batches = results[1] as List<Map<String, dynamic>>;
    final currentYear = DateTime.now().year;
    final cohorts = <FertilizerPalmCohort>[];
    var missingMainAgeCount = 0;

    final plantingYear = widget.farm.plantingYear;
    if (plantingYear == null) {
      missingMainAgeCount = widget.farm.normalCount;
    } else {
      cohorts.add(
        FertilizerPalmCohort(
          ageYears: currentYear - plantingYear,
          count: widget.farm.normalCount,
        ),
      );
    }

    var batchCount = 0;
    for (final batch in batches) {
      final count = (batch['count'] as num).toInt();
      batchCount += count;
      cohorts.add(
        FertilizerPalmCohort(
          ageYears: currentYear - (batch['planted_year'] as num).toInt(),
          count: count,
        ),
      );
    }

    final legacySisipanCount = (widget.farm.sisipanCount - batchCount).clamp(
      0,
      widget.farm.sisipanCount,
    );
    final calculation = FertilizerDoseCalculator.calculate(
      cohorts: cohorts,
      ageBands: guide.ageBands,
      rates: guide.rates,
    );
    return _CalculatorData(
      guide: guide,
      calculation: calculation,
      legacySisipanCount: legacySisipanCount,
      abnormalCount: widget.farm.abnormalCount,
      sawitJantanCount: widget.farm.sawitJantanCount,
      missingMainAgeCount: missingMainAgeCount,
    );
  }

  void _reload() => setState(() => _dataFuture = _loadData());

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Kalkulator dosis pupuk')),
    body: FutureBuilder<_CalculatorData>(
      future: _dataFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _LoadError(error: snapshot.error, onRetry: _reload);
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final data = snapshot.data!;
        if (data.guide.ageBands.isEmpty) {
          return _LoadError(error: 'Data panduan kosong.', onRetry: _reload);
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            _FarmCard(farm: widget.farm, soilType: _soilType),
            const SizedBox(height: 14),
            _CountSummary(data: data),
            const SizedBox(height: 14),
            if (data.calculation.groups.isEmpty)
              const _EmptyCalculation()
            else ...[
              for (final group in data.calculation.groups) ...[
                _DoseGroupCard(group: group),
                const SizedBox(height: 12),
              ],
              _TotalsCard(calculation: data.calculation),
            ],
            const SizedBox(height: 14),
            _ExclusionsCard(data: data),
            const SizedBox(height: 14),
            const _ActionNote(),
          ],
        );
      },
    ),
  );
}

class _CalculatorData {
  const _CalculatorData({
    required this.guide,
    required this.calculation,
    required this.legacySisipanCount,
    required this.abnormalCount,
    required this.sawitJantanCount,
    required this.missingMainAgeCount,
  });

  final FertilizerGuideData guide;
  final FertilizerDoseCalculation calculation;
  final int legacySisipanCount;
  final int abnormalCount;
  final int sawitJantanCount;
  final int missingMainAgeCount;

  int get totalExcludedCount =>
      calculation.excludedPalmCount +
      legacySisipanCount +
      abnormalCount +
      sawitJantanCount +
      missingMainAgeCount;
}

class _FarmCard extends StatelessWidget {
  const _FarmCard({required this.farm, required this.soilType});

  final PalmFarm farm;
  final String soilType;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: SawitQColors.forest,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'ESTIMASI KEBUTUHAN',
          style: TextStyle(
            color: Colors.white70,
            fontSize: 11,
            letterSpacing: 1.1,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          farm.name,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '${soilType == 'peat' ? 'Tanah gambut' : 'Tanah mineral'} · '
          '${formatThousands(farm.areaHectares, decimals: 2)} ha',
          style: const TextStyle(color: Colors.white70),
        ),
      ],
    ),
  );
}

class _CountSummary extends StatelessWidget {
  const _CountSummary({required this.data});

  final _CalculatorData data;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: _MetricCard(
          label: 'Pokok dihitung',
          value: formatThousands(data.calculation.includedPalmCount),
          icon: Icons.check_circle_outline,
          color: SawitQColors.forest,
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: _MetricCard(
          label: 'Pokok dikecualikan',
          value: formatThousands(data.totalExcludedCount),
          icon: Icons.remove_circle_outline,
          color: SawitQColors.orangeDark,
        ),
      ),
    ],
  );
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: SawitQColors.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: SawitQColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(height: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
        Text(
          label,
          style: const TextStyle(color: SawitQColors.mutedText, fontSize: 11),
        ),
      ],
    ),
  );
}

class _DoseGroupCard extends StatelessWidget {
  const _DoseGroupCard({required this.group});

  final FertilizerDoseGroup group;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    color: SawitQColors.surface,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: SawitQColors.border),
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Umur ${group.ageBand.ageBand} tahun',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                '${formatThousands(group.palmCount)} pokok',
                style: const TextStyle(
                  color: SawitQColors.forest,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Row(
            children: [
              Expanded(child: Text('Pupuk', style: _headerStyle)),
              SizedBox(
                width: 72,
                child: Text(
                  'Smt. 1',
                  textAlign: TextAlign.end,
                  style: _headerStyle,
                ),
              ),
              SizedBox(width: 8),
              SizedBox(
                width: 72,
                child: Text(
                  'Smt. 2',
                  textAlign: TextAlign.end,
                  style: _headerStyle,
                ),
              ),
              SizedBox(width: 8),
              SizedBox(
                width: 72,
                child: Text(
                  'Tahun',
                  textAlign: TextAlign.end,
                  style: _headerStyle,
                ),
              ),
            ],
          ),
          const Divider(height: 14),
          for (final line in group.lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          line.rate.fertilizerName,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          '${formatThousands(line.rate.semester1KgPerPalm, decimals: 3)} / ${formatThousands(line.rate.semester2KgPerPalm, decimals: 3)} kg per pokok',
                          style: const TextStyle(
                            color: SawitQColors.mutedText,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 72,
                    child: Text(
                      '${formatThousands(line.semester1TotalKg, decimals: 2)} kg',
                      textAlign: TextAlign.end,
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 72,
                    child: Text(
                      '${formatThousands(line.semester2TotalKg, decimals: 2)} kg',
                      textAlign: TextAlign.end,
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 72,
                    child: Text(
                      '${formatThousands(line.annualTotalKg, decimals: 2)} kg',
                      textAlign: TextAlign.end,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const Divider(height: 14),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Total semua pupuk',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              SizedBox(
                width: 72,
                child: Text(
                  '${formatThousands(group.semester1TotalKg, decimals: 2)} kg',
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 72,
                child: Text(
                  '${formatThousands(group.semester2TotalKg, decimals: 2)} kg',
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 72,
                child: Text(
                  '${formatThousands(group.calculatedAnnualTotalKg, decimals: 2)} kg',
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: SawitQColors.forest,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

const _headerStyle = TextStyle(
  color: SawitQColors.mutedText,
  fontSize: 10,
  fontWeight: FontWeight.w700,
);

class _TotalsCard extends StatelessWidget {
  const _TotalsCard({required this.calculation});

  final FertilizerDoseCalculation calculation;

  @override
  Widget build(BuildContext context) {
    final semester1 = calculation.groups.fold<double>(
      0,
      (total, group) => total + group.semester1TotalKg,
    );
    final semester2 = calculation.groups.fold<double>(
      0,
      (total, group) => total + group.semester2TotalKg,
    );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: SawitQColors.paleGreen,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'TOTAL KEBUN',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: SawitQColors.forest,
            ),
          ),
          const SizedBox(height: 10),
          _TotalRow(label: 'Semester 1', kg: semester1),
          _TotalRow(label: 'Semester 2', kg: semester2),
          const Divider(),
          _TotalRow(
            label: 'Total tahunan dihitung',
            kg: semester1 + semester2,
            bold: true,
          ),
          const SizedBox(height: 8),
          Text(
            '${formatThousands(calculation.includedPalmCount)} pokok produktif umur 3+ · hasil berasal dari penjumlahan dosis DB × jumlah pokok.',
            style: const TextStyle(color: SawitQColors.mutedText, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _TotalRow extends StatelessWidget {
  const _TotalRow({required this.label, required this.kg, this.bold = false});

  final String label;
  final double kg;
  final bool bold;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
            ),
          ),
        ),
        Text(
          '${formatThousands(kg, decimals: 2)} kg',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: bold ? SawitQColors.forest : SawitQColors.text,
          ),
        ),
      ],
    ),
  );
}

class _ExclusionsCard extends StatelessWidget {
  const _ExclusionsCard({required this.data});

  final _CalculatorData data;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: SawitQColors.surface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: SawitQColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Pokok yang tidak dihitung',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        _ExclusionRow(
          label: 'Umur belum 3 tahun',
          count: data.calculation.immaturePalmCount,
        ),
        _ExclusionRow(
          label: 'Umur utama belum diisi',
          count: data.missingMainAgeCount,
        ),
        _ExclusionRow(
          label: 'Sisipan tanpa rincian batch',
          count: data.legacySisipanCount,
        ),
        _ExclusionRow(label: 'Pokok abnormal', count: data.abnormalCount),
        _ExclusionRow(label: 'Sawit jantan', count: data.sawitJantanCount),
        _ExclusionRow(
          label: 'Tidak cocok dengan rentang panduan',
          count: data.calculation.unmatchedPalmCount,
        ),
        const SizedBox(height: 8),
        const Text(
          'Sisipan lama yang tidak memiliki catatan tahun tanam per batch sengaja diabaikan; '
          'tambahkan catatan batch agar dapat dihitung berdasarkan umur.',
          style: TextStyle(
            color: SawitQColors.mutedText,
            fontSize: 11,
            height: 1.4,
          ),
        ),
      ],
    ),
  );
}

class _ExclusionRow extends StatelessWidget {
  const _ExclusionRow({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(child: Text(label, style: const TextStyle(fontSize: 12))),
        Text(
          formatThousands(count),
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
        ),
      ],
    ),
  );
}

class _EmptyCalculation extends StatelessWidget {
  const _EmptyCalculation();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: SawitQColors.surface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: SawitQColors.border),
    ),
    child: const Text(
      'Belum ada pokok umur 3 tahun ke atas yang memiliki umur dalam panduan. '
      'Pokok muda tidak dimasukkan dalam rekomendasi dosis ini.',
      style: TextStyle(height: 1.4),
    ),
  );
}

class _ActionNote extends StatelessWidget {
  const _ActionNote();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: SawitQColors.orangeSoft,
      borderRadius: BorderRadius.circular(16),
    ),
    child: const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.warning_amber_rounded, color: SawitQColors.orangeDark),
        SizedBox(width: 10),
        Expanded(
          child: Text(
            'Ini estimasi acuan, bukan rencana pemupukan tersimpan. Validasi '
            'dengan agronom berdasarkan analisis tanah/daun dan kondisi kebun. '
            'Jumlah pupuk aktual dapat berbeda dari total tahunan tercetak pada '
            'panduan karena angka per semester dihitung langsung.',
            style: TextStyle(height: 1.4),
          ),
        ),
      ],
    ),
  );
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.error, required this.onRetry});

  final Object? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.cloud_off_outlined,
            size: 40,
            color: SawitQColors.orangeDark,
          ),
          const SizedBox(height: 12),
          const Text(
            'Kalkulasi belum dapat dimuat',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          const Text(
            'Periksa koneksi, penerapan migration panduan, serta ketersediaan '
            'data batch sisipan untuk kebun ini.',
            textAlign: TextAlign.center,
          ),
          if (error != null) ...[
            const SizedBox(height: 8),
            Text(
              error.toString(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: SawitQColors.mutedText,
                fontSize: 11,
              ),
            ),
          ],
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Coba lagi'),
          ),
        ],
      ),
    ),
  );
}
