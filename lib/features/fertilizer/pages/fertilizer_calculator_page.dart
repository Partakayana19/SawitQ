import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../theme/sawitq_theme.dart';
import '../../farms/data/farm_repository.dart';
import '../../farms/models/palm_farm.dart';
import '../../shared/utils/number_format.dart';
import '../data/fertilizer_guide_repository.dart';
import '../models/fertilizer_guide.dart';
import '../widgets/npk_dose_reference_table.dart';

enum _CalculatorMode { standard, npk }

class FertilizerCalculatorPage extends StatefulWidget {
  const FertilizerCalculatorPage({
    required this.farm,
    this.soilTypeOverride,
    this.startInNpkMode = false,
    super.key,
  });

  final PalmFarm farm;
  final String? soilTypeOverride;
  final bool startInNpkMode;

  @override
  State<FertilizerCalculatorPage> createState() =>
      _FertilizerCalculatorPageState();
}

class _FertilizerCalculatorPageState extends State<FertilizerCalculatorPage> {
  late Future<_CalculatorData> _dataFuture;
  late final TextEditingController _normalCountController;
  late final TextEditingController _plantingYearController;
  late final TextEditingController _npkFormulaController;
  final Map<String, TextEditingController> _manualDoseControllers = {};
  final Map<String, TextEditingController> _npkDoseControllers = {};
  _CalculatorMode _calculatorMode = _CalculatorMode.standard;
  bool _hasCustomInputs = false;

  @override
  void initState() {
    super.initState();
    _calculatorMode = widget.startInNpkMode
        ? _CalculatorMode.npk
        : _CalculatorMode.standard;
    _normalCountController = TextEditingController(
      text: formatThousands(widget.farm.normalCount),
    );
    _plantingYearController = TextEditingController(
      text: widget.farm.plantingYear?.toString() ?? '',
    );
    _npkFormulaController = TextEditingController();
    _dataFuture = _loadData();
  }

  Future<_CalculatorData> _loadData() async {
    final client = Supabase.instance.client;
    final farmRepository = FarmRepository(client);
    final farm = await farmRepository.fetchById(widget.farm.id);
    final guideRepository = FertilizerGuideRepository(client);
    final soilType = widget.soilTypeOverride ?? farm.soilType;
    final results = await Future.wait([
      guideRepository.fetchGuide(soilType),
      farmRepository.fetchSisipanBatches(farm.id),
    ]);
    final guide = results[0] as FertilizerGuideData;
    final batches = results[1] as List<FarmSisipanBatch>;
    if (!_hasCustomInputs) {
      _normalCountController.text = formatThousands(farm.normalCount);
      _plantingYearController.text = farm.plantingYear?.toString() ?? '';
    }
    return _CalculatorData(
      farm: farm,
      soilType: soilType,
      guide: guide,
      sisipanBatches: batches,
    );
  }

  void _reload() => setState(() {
    _hasCustomInputs = false;
    _dataFuture = _loadData();
  });

  void _updateInputs(String _) => setState(() => _hasCustomInputs = true);

  TextEditingController _manualDoseController(String code, int semester) =>
      _manualDoseControllers.putIfAbsent(
        '$code-$semester',
        TextEditingController.new,
      );

  TextEditingController _npkDoseController(String ageBandId, int semester) =>
      _npkDoseControllers.putIfAbsent(
        '$ageBandId-$semester',
        TextEditingController.new,
      );

  double _manualDoseTotal(List<FertilizerGuideRate> rates, int semester) {
    final codes = rates.map((rate) => rate.fertilizerCode).toSet();
    return codes.fold<double>(0, (total, code) {
      final value = parseGroupedNumber(
        _manualDoseController(code, semester).text,
      );
      return total + (value != null && value > 0 ? value : 0);
    });
  }

  double _npkSemesterTotal(List<FertilizerDoseGroup> groups, int semester) =>
      groups.fold<double>(0, (total, group) {
        final dosePerPalm =
            parseGroupedNumber(
              _npkDoseController(group.ageBand.id, semester).text,
            ) ??
            0;
        return total + (dosePerPalm > 0 ? dosePerPalm : 0) * group.palmCount;
      });

  void _clearManualDoses(List<FertilizerGuideRate> rates) {
    for (final code in rates.map((rate) => rate.fertilizerCode).toSet()) {
      _manualDoseController(code, 1).clear();
      _manualDoseController(code, 2).clear();
    }
    setState(() {});
  }

  void _clearNpkDoses(List<FertilizerDoseGroup> groups) {
    for (final group in groups) {
      _npkDoseController(group.ageBand.id, 1).clear();
      _npkDoseController(group.ageBand.id, 2).clear();
    }
    setState(() {});
  }

  void _resetInputs(PalmFarm farm) {
    setState(() => _hasCustomInputs = false);
    _normalCountController.text = formatThousands(farm.normalCount);
    _plantingYearController.text = farm.plantingYear?.toString() ?? '';
  }

  @override
  void dispose() {
    _normalCountController.dispose();
    _plantingYearController.dispose();
    _npkFormulaController.dispose();
    for (final controller in _manualDoseControllers.values) {
      controller.dispose();
    }
    for (final controller in _npkDoseControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Kalkulator dosis pupuk'),
      actions: [
        IconButton(
          tooltip: 'Perbarui data kebun dan panduan',
          onPressed: _reload,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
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
        final currentYear = DateTime.now().year;
        final normalPalmCount =
            parseGroupedInt(_normalCountController.text) ?? 0;
        final enteredPlantingYear = parseGroupedInt(
          _plantingYearController.text,
        );
        final plantingYear =
            enteredPlantingYear != null &&
                enteredPlantingYear >= 1900 &&
                enteredPlantingYear <= currentYear
            ? enteredPlantingYear
            : null;
        final plantingYearError =
            _plantingYearController.text.trim().isEmpty || plantingYear != null
            ? null
            : 'Masukkan tahun 1900–$currentYear.';
        final estimate = FertilizerDoseCalculator.calculateForFarm(
          farm: data.farm,
          sisipanBatches: data.sisipanBatches,
          normalPalmCount: normalPalmCount,
          plantingYear: plantingYear,
          calculationYear: currentYear,
          ageBands: data.guide.ageBands,
          rates: data.guide.rates,
        );
        final additionalSemester1Kg = _manualDoseTotal(data.guide.rates, 1);
        final additionalSemester2Kg = _manualDoseTotal(data.guide.rates, 2);
        final npkSemester1Kg = _npkSemesterTotal(estimate.dose.groups, 1);
        final npkSemester2Kg = _npkSemesterTotal(estimate.dose.groups, 2);
        final isNpkMode = _calculatorMode == _CalculatorMode.npk;
        final manualRates = <String, FertilizerGuideRate>{
          for (final rate in data.guide.rates) rate.fertilizerCode: rate,
        }.values.toList();
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            _FarmCard(
              farm: data.farm,
              soilType: data.soilType,
              annualTotalKg: isNpkMode
                  ? npkSemester1Kg + npkSemester2Kg
                  : estimate.dose.calculatedAnnualTotalKg +
                        additionalSemester1Kg +
                        additionalSemester2Kg,
              includedPalmCount: estimate.dose.includedPalmCount,
              totalLabel: isNpkMode
                  ? 'Estimasi NPK manual per tahun'
                  : 'Estimasi acuan + tambahan per tahun',
            ),
            const SizedBox(height: 14),
            _CalculationInputsCard(
              normalCountController: _normalCountController,
              plantingYearController: _plantingYearController,
              plantingYearError: plantingYearError,
              hasCustomInputs: _hasCustomInputs,
              onChanged: _updateInputs,
              onReset: () => _resetInputs(data.farm),
            ),
            const SizedBox(height: 14),
            _CountSummary(data: estimate),
            const SizedBox(height: 14),
            _CalculatorModeSelector(
              selectedMode: _calculatorMode,
              onChanged: (mode) => setState(() => _calculatorMode = mode),
            ),
            const SizedBox(height: 12),
            if (isNpkMode) ...[
              if (estimate.dose.groups.isEmpty) const _EmptyCalculation(),
              _NpkManualDoseCard(
                groups: estimate.dose.groups,
                formulaController: _npkFormulaController,
                controllerFor: _npkDoseController,
                onChanged: _updateInputs,
                onClear: () => _clearNpkDoses(estimate.dose.groups),
              ),
              const SizedBox(height: 12),
              _NpkReferencePanel(isPeat: data.soilType == 'peat'),
              const SizedBox(height: 12),
              _NpkTotalsCard(
                formula: _npkFormulaController.text.trim(),
                semester1Kg: npkSemester1Kg,
                semester2Kg: npkSemester2Kg,
                includedPalmCount: estimate.dose.includedPalmCount,
              ),
            ] else ...[
              if (estimate.dose.groups.isEmpty)
                const _EmptyCalculation()
              else ...[
                for (final group in estimate.dose.groups) ...[
                  _DoseGroupCard(group: group),
                  const SizedBox(height: 12),
                ],
              ],
              _ManualDoseCard(
                rates: manualRates,
                controllerFor: _manualDoseController,
                onChanged: _updateInputs,
                onClear: () => _clearManualDoses(manualRates),
              ),
              const SizedBox(height: 12),
              _TotalsCard(
                calculation: estimate.dose,
                additionalSemester1Kg: additionalSemester1Kg,
                additionalSemester2Kg: additionalSemester2Kg,
              ),
            ],
            const SizedBox(height: 14),
            _ExclusionsCard(data: estimate),
            const SizedBox(height: 14),
            _ActionNote(soilType: data.soilType),
          ],
        );
      },
    ),
  );
}

class _CalculatorData {
  const _CalculatorData({
    required this.farm,
    required this.soilType,
    required this.guide,
    required this.sisipanBatches,
  });

  final PalmFarm farm;
  final String soilType;
  final FertilizerGuideData guide;
  final List<FarmSisipanBatch> sisipanBatches;
}

class _FarmCard extends StatelessWidget {
  const _FarmCard({
    required this.farm,
    required this.soilType,
    required this.annualTotalKg,
    required this.includedPalmCount,
    required this.totalLabel,
  });

  final PalmFarm farm;
  final String soilType;
  final double annualTotalKg;
  final int includedPalmCount;
  final String totalLabel;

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
          '${formatThousands(annualTotalKg, decimals: 2)} kg',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 30,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 3),
        Text(totalLabel, style: TextStyle(color: Colors.white70, fontSize: 12)),
        const SizedBox(height: 12),
        Text(
          '${farm.name} · ${soilType == 'peat' ? 'Simulasi tanah gambut' : 'Tanah mineral'}',
          style: const TextStyle(color: Colors.white70),
        ),
        const SizedBox(height: 3),
        Text(
          '${formatThousands(includedPalmCount)} pokok terhitung · ${formatThousands(farm.areaHectares, decimals: 2)} ha',
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
      ],
    ),
  );
}

class _CalculationInputsCard extends StatelessWidget {
  const _CalculationInputsCard({
    required this.normalCountController,
    required this.plantingYearController,
    required this.plantingYearError,
    required this.hasCustomInputs,
    required this.onChanged,
    required this.onReset,
  });

  final TextEditingController normalCountController;
  final TextEditingController plantingYearController;
  final String? plantingYearError;
  final bool hasCustomInputs;
  final ValueChanged<String> onChanged;
  final VoidCallback onReset;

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
        Row(
          children: [
            const Expanded(
              child: Text(
                'Data perhitungan',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              ),
            ),
            if (hasCustomInputs)
              TextButton.icon(
                onPressed: onReset,
                icon: const Icon(Icons.restart_alt_rounded, size: 18),
                label: const Text('Reset'),
              ),
          ],
        ),
        const SizedBox(height: 4),
        const Text(
          'Ubah angka untuk melihat estimasi baru. Data kebun tidak disimpan.',
          style: TextStyle(color: SawitQColors.mutedText, fontSize: 11),
        ),
        const SizedBox(height: 13),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                controller: normalCountController,
                keyboardType: TextInputType.number,
                inputFormatters: const [ThousandsInputFormatter()],
                onChanged: onChanged,
                decoration: const InputDecoration(
                  labelText: 'Pokok normal',
                  suffixText: 'pokok',
                  prefixIcon: Icon(Icons.park_outlined),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: plantingYearController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                maxLength: 4,
                onChanged: onChanged,
                decoration: InputDecoration(
                  labelText: 'Tahun tanam',
                  prefixIcon: const Icon(Icons.calendar_today_outlined),
                  errorText: plantingYearError,
                  helperText: plantingYearController.text.trim().isEmpty
                      ? 'Wajib untuk menghitung umur'
                      : null,
                  counterText: '',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.sync_rounded, size: 16, color: SawitQColors.forest),
            SizedBox(width: 7),
            Expanded(
              child: Text(
                'Batch sisipan terdaftar ikut dihitung otomatis berdasarkan tahun tanamnya.',
                style: TextStyle(
                  color: SawitQColors.mutedText,
                  fontSize: 11,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _CountSummary extends StatelessWidget {
  const _CountSummary({required this.data});

  final FertilizerFarmDoseCalculation data;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: _MetricCard(
          label: 'Pokok dihitung',
          value: formatThousands(data.dose.includedPalmCount),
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

class _CalculatorModeSelector extends StatelessWidget {
  const _CalculatorModeSelector({
    required this.selectedMode,
    required this.onChanged,
  });

  final _CalculatorMode selectedMode;
  final ValueChanged<_CalculatorMode> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: SawitQColors.surface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: SawitQColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Jenis perhitungan',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        SegmentedButton<_CalculatorMode>(
          segments: const [
            ButtonSegment(
              value: _CalculatorMode.standard,
              label: Text('Standar panduan'),
              icon: Icon(Icons.fact_check_outlined),
            ),
            ButtonSegment(
              value: _CalculatorMode.npk,
              label: Text('NPK manual'),
              icon: Icon(Icons.grass_rounded),
            ),
          ],
          showSelectedIcon: false,
          selected: {selectedMode},
          onSelectionChanged: (selection) => onChanged(selection.first),
        ),
      ],
    ),
  );
}

class _NpkReferencePanel extends StatelessWidget {
  const _NpkReferencePanel({required this.isPeat});

  final bool isPeat;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    color: SawitQColors.surface,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: SawitQColors.border),
    ),
    child: ExpansionTile(
      tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
      childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
      title: const Text(
        'Tabel acuan NPK dari panduan',
        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
      ),
      subtitle: Text(
        '${isPeat ? 'Tanah gambut' : 'Tanah mineral'} · acuan umur 0–36 bulan',
        style: const TextStyle(color: SawitQColors.mutedText, fontSize: 11),
      ),
      children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 10),
          child: Text(
            'Tabel yang sama dengan halaman panduan. Satuan tabel adalah gram per pokok per aplikasi; kolom kalkulator tetap diisi manual dalam kg per pokok per semester.',
            style: TextStyle(
              color: SawitQColors.mutedText,
              fontSize: 11,
              height: 1.4,
            ),
          ),
        ),
        NpkDoseReferenceTable(isPeat: isPeat),
      ],
    ),
  );
}

class _NpkManualDoseCard extends StatelessWidget {
  const _NpkManualDoseCard({
    required this.groups,
    required this.formulaController,
    required this.controllerFor,
    required this.onChanged,
    required this.onClear,
  });

  final List<FertilizerDoseGroup> groups;
  final TextEditingController formulaController;
  final TextEditingController Function(String ageBandId, int semester)
  controllerFor;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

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
        Row(
          children: [
            const Expanded(
              child: Text(
                'Dosis NPK per kelompok umur',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
            ),
            TextButton.icon(
              onPressed: onClear,
              icon: const Icon(Icons.backspace_outlined, size: 17),
              label: const Text('Hapus'),
            ),
          ],
        ),
        const SizedBox(height: 3),
        const Text(
          'Masukkan dosis dari label produk atau rekomendasi agronom. Kalkulator mengalikan dosis per pokok dengan jumlah pokok pada kelompok umur.',
          style: TextStyle(
            color: SawitQColors.mutedText,
            fontSize: 11,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: formulaController,
          onChanged: onChanged,
          decoration: const InputDecoration(
            labelText: 'Formula / nama produk NPK',
            hintText: 'Contoh: NPK 15-15-15',
            prefixIcon: Icon(Icons.inventory_2_outlined),
          ),
        ),
        const SizedBox(height: 12),
        if (groups.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Belum ada pokok umur 3 tahun ke atas yang cocok dengan kelompok umur panduan. Isi tahun tanam atau perbarui data kebun untuk menghitung dosis NPK per pokok.',
              style: TextStyle(
                color: SawitQColors.mutedText,
                fontSize: 11,
                height: 1.4,
              ),
            ),
          )
        else
          for (var index = 0; index < groups.length; index++) ...[
            _NpkAgeDoseRow(
              group: groups[index],
              semester1Controller: controllerFor(groups[index].ageBand.id, 1),
              semester2Controller: controllerFor(groups[index].ageBand.id, 2),
              onChanged: onChanged,
            ),
            if (index < groups.length - 1) const SizedBox(height: 8),
          ],
        const SizedBox(height: 10),
        const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.info_outline_rounded,
              size: 15,
              color: SawitQColors.forest,
            ),
            SizedBox(width: 7),
            Expanded(
              child: Text(
                'Dosis diisi dalam kg per pokok per semester. Ini simulasi manual, bukan rekomendasi otomatis atau data tersimpan.',
                style: TextStyle(
                  color: SawitQColors.mutedText,
                  fontSize: 10,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _NpkAgeDoseRow extends StatelessWidget {
  const _NpkAgeDoseRow({
    required this.group,
    required this.semester1Controller,
    required this.semester2Controller,
    required this.onChanged,
  });

  final FertilizerDoseGroup group;
  final TextEditingController semester1Controller;
  final TextEditingController semester2Controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: SawitQColors.canvas,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Umur ${group.ageBand.ageBand} tahun',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              '${formatThousands(group.palmCount)} pokok',
              style: const TextStyle(
                color: SawitQColors.forest,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        Row(
          children: [
            Expanded(
              child: _ManualDoseField(
                controller: semester1Controller,
                label: 'Smt. 1 · kg/pokok',
                onChanged: onChanged,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ManualDoseField(
                controller: semester2Controller,
                label: 'Smt. 2 · kg/pokok',
                onChanged: onChanged,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _NpkTotalsCard extends StatelessWidget {
  const _NpkTotalsCard({
    required this.formula,
    required this.semester1Kg,
    required this.semester2Kg,
    required this.includedPalmCount,
  });

  final String formula;
  final double semester1Kg;
  final double semester2Kg;
  final int includedPalmCount;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: SawitQColors.paleGreen,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          formula.isEmpty ? 'TOTAL NPK KEBUN' : 'TOTAL $formula KEBUN',
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            color: SawitQColors.forest,
          ),
        ),
        const SizedBox(height: 10),
        _TotalRow(label: 'Semester 1', kg: semester1Kg),
        _TotalRow(label: 'Semester 2', kg: semester2Kg),
        const Divider(),
        _TotalRow(
          label: 'Total tahunan NPK',
          kg: semester1Kg + semester2Kg,
          bold: true,
        ),
        const SizedBox(height: 8),
        Text(
          '${formatThousands(includedPalmCount)} pokok terhitung sesuai kelompok umur. Periksa kembali formula dan dosis produk sebelum aplikasi.',
          style: const TextStyle(color: SawitQColors.mutedText, fontSize: 11),
        ),
      ],
    ),
  );
}

class _ManualDoseCard extends StatelessWidget {
  const _ManualDoseCard({
    required this.rates,
    required this.controllerFor,
    required this.onChanged,
    required this.onClear,
  });

  final List<FertilizerGuideRate> rates;
  final TextEditingController Function(String code, int semester) controllerFor;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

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
        Row(
          children: [
            const Expanded(
              child: Text(
                'Tambahan dosis manual',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
            ),
            TextButton.icon(
              onPressed: onClear,
              icon: const Icon(Icons.backspace_outlined, size: 17),
              label: const Text('Hapus'),
            ),
          ],
        ),
        const SizedBox(height: 3),
        const Text(
          'Isi tambahan kg untuk seluruh kebun. Jumlah ini akan ditambahkan ke estimasi acuan per semester.',
          style: TextStyle(
            color: SawitQColors.mutedText,
            fontSize: 11,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 12),
        for (var index = 0; index < rates.length; index++) ...[
          _ManualDoseRow(
            rate: rates[index],
            semester1Controller: controllerFor(rates[index].fertilizerCode, 1),
            semester2Controller: controllerFor(rates[index].fertilizerCode, 2),
            onChanged: onChanged,
          ),
          if (index < rates.length - 1) const SizedBox(height: 8),
        ],
        const SizedBox(height: 10),
        const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.info_outline_rounded,
              size: 15,
              color: SawitQColors.forest,
            ),
            SizedBox(width: 7),
            Expanded(
              child: Text(
                'Tambahan manual hanya simulasi kalkulator dan tidak mengubah standar panduan atau menyimpan data kebun.',
                style: TextStyle(
                  color: SawitQColors.mutedText,
                  fontSize: 10,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _ManualDoseRow extends StatelessWidget {
  const _ManualDoseRow({
    required this.rate,
    required this.semester1Controller,
    required this.semester2Controller,
    required this.onChanged,
  });

  final FertilizerGuideRate rate;
  final TextEditingController semester1Controller;
  final TextEditingController semester2Controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: SawitQColors.canvas,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          rate.fertilizerName,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 7),
        Row(
          children: [
            Expanded(
              child: _ManualDoseField(
                controller: semester1Controller,
                label: 'Smt. 1',
                onChanged: onChanged,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ManualDoseField(
                controller: semester2Controller,
                label: 'Smt. 2',
                onChanged: onChanged,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _ManualDoseField extends StatelessWidget {
  const _ManualDoseField({
    required this.controller,
    required this.label,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    inputFormatters: const [ThousandsInputFormatter(allowDecimal: true)],
    onChanged: onChanged,
    decoration: InputDecoration(
      labelText: label,
      suffixText: 'kg',
      isDense: true,
      filled: true,
      fillColor: SawitQColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 11, vertical: 11),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: SawitQColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: SawitQColors.border),
      ),
    ),
  );
}

class _TotalsCard extends StatelessWidget {
  const _TotalsCard({
    required this.calculation,
    required this.additionalSemester1Kg,
    required this.additionalSemester2Kg,
  });

  final FertilizerDoseCalculation calculation;
  final double additionalSemester1Kg;
  final double additionalSemester2Kg;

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
          _TotalRow(label: 'Acuan Semester 1', kg: semester1),
          _TotalRow(
            label: 'Tambahan manual Semester 1',
            kg: additionalSemester1Kg,
          ),
          _TotalRow(
            label: 'Total Semester 1',
            kg: semester1 + additionalSemester1Kg,
            bold: true,
          ),
          const SizedBox(height: 6),
          _TotalRow(label: 'Acuan Semester 2', kg: semester2),
          _TotalRow(
            label: 'Tambahan manual Semester 2',
            kg: additionalSemester2Kg,
          ),
          _TotalRow(
            label: 'Total Semester 2',
            kg: semester2 + additionalSemester2Kg,
            bold: true,
          ),
          const Divider(),
          _TotalRow(
            label: 'Total tahunan + tambahan',
            kg:
                semester1 +
                semester2 +
                additionalSemester1Kg +
                additionalSemester2Kg,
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

  final FertilizerFarmDoseCalculation data;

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
          count: data.dose.immaturePalmCount,
        ),
        _ExclusionRow(
          label: 'Umur utama belum diisi',
          count: data.missingMainAgeCount,
        ),
        _ExclusionRow(
          label: 'Sisipan tanpa rincian batch',
          count: data.legacySisipanCount,
        ),
        _ExclusionRow(label: 'Pokok abnormal', count: data.abnormalPalmCount),
        _ExclusionRow(label: 'Sawit jantan', count: data.malePalmCount),
        _ExclusionRow(
          label: 'Tidak cocok dengan rentang panduan',
          count: data.dose.unmatchedPalmCount,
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
  const _ActionNote({required this.soilType});

  final String soilType;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: SawitQColors.orangeSoft,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline_rounded, color: SawitQColors.forest),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            'Estimasi mengikuti standar tanah '
            '${soilType == 'peat' ? 'gambut' : 'mineral'} dan umur pokok pada panduan. '
            'Total tahunan menjumlahkan dosis Semester 1 dan 2; nilai ini '
            'merupakan simulasi, bukan rencana pemupukan tersimpan. Validasi '
            'dengan agronom berdasarkan analisis tanah/daun dan kondisi kebun.',
            style: const TextStyle(height: 1.4),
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
