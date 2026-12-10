import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../theme/sawitq_theme.dart';
import '../../farms/models/palm_farm.dart';
import '../../shared/utils/number_format.dart';
import '../data/fertilizer_guide_repository.dart';
import '../models/fertilizer_guide.dart';
import '../widgets/npk_dose_reference_table.dart';

enum _FertilizerGuideType { single, npk }

class FertilizerGuidePage extends StatefulWidget {
  const FertilizerGuidePage({required this.farm, super.key});

  final PalmFarm farm;

  @override
  State<FertilizerGuidePage> createState() => _FertilizerGuidePageState();
}

class _FertilizerGuidePageState extends State<FertilizerGuidePage> {
  late Future<Map<String, FertilizerGuideData>> _guideFuture;
  late String _selectedSoilType;
  _FertilizerGuideType _selectedGuideType = _FertilizerGuideType.single;

  @override
  void initState() {
    super.initState();
    _selectedSoilType = widget.farm.soilType;
    _guideFuture = _loadGuides();
  }

  Future<Map<String, FertilizerGuideData>> _loadGuides() =>
      FertilizerGuideRepository(Supabase.instance.client).fetchAllGuides();

  void _reload() => setState(() => _guideFuture = _loadGuides());

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Panduan dosis pupuk'),
      actions: [
        IconButton(
          tooltip: 'Perbarui panduan',
          onPressed: _reload,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    body: FutureBuilder<Map<String, FertilizerGuideData>>(
      future: _guideFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _LoadError(onRetry: _reload, error: snapshot.error);
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final allGuides = snapshot.data!;
        final data = allGuides[_selectedSoilType];
        if (data == null || data.ageBands.isEmpty) {
          return _LoadError(onRetry: _reload, error: 'Data panduan kosong.');
        }
        final farmAge = widget.farm.plantingYear == null
            ? null
            : DateTime.now().year - widget.farm.plantingYear!;
        final currentBand = farmAge == null
            ? null
            : data.ageBands
                  .where((band) => band.containsAge(farmAge))
                  .firstOrNull;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            _GuideHero(farm: widget.farm, selectedSoilType: _selectedSoilType),
            const SizedBox(height: 16),
            _SoilTypeSelector(
              selectedSoilType: _selectedSoilType,
              farmSoilType: widget.farm.soilType,
              onChanged: (soilType) =>
                  setState(() => _selectedSoilType = soilType),
            ),
            const SizedBox(height: 12),
            _FertilizerGuideTypeSelector(
              selectedType: _selectedGuideType,
              onChanged: (type) => setState(() => _selectedGuideType = type),
            ),
            const SizedBox(height: 14),
            const _ReferenceNotice(),
            const SizedBox(height: 18),
            if (_selectedGuideType == _FertilizerGuideType.single) ...[
              _GuideSectionHeading(
                soilType: _selectedSoilType,
                bandCount: data.ageBands.length,
                farmAgeBand: currentBand?.ageBand,
              ),
              const SizedBox(height: 10),
              for (final band in data.ageBands) ...[
                _AgeBandCard(
                  band: band,
                  rates: data.rates
                      .where((rate) => rate.ageBandId == band.id)
                      .toList(),
                  isFarmAge: currentBand?.id == band.id,
                ),
                const SizedBox(height: 12),
              ],
            ] else ...[
              _NpkGuideCard(
                soilType: _selectedSoilType,
                farmAgeBand: currentBand?.ageBand,
              ),
              const SizedBox(height: 12),
            ],
            const SizedBox(height: 8),
            Text(
              _selectedGuideType == _FertilizerGuideType.npk
                  ? 'Dosis pada tabel adalah acuan per pokok untuk setiap waktu aplikasi. Konfirmasi kembali dengan label produk, analisis tanah/daun, dan rekomendasi agronom setempat.'
                  : 'Angka merupakan dosis acuan per pokok, dipisahkan menurut umur tanaman dan semester. Konfirmasi kembali dengan analisis tanah/daun serta rekomendasi agronom setempat.',
              style: TextStyle(color: SawitQColors.mutedText, fontSize: 12),
            ),
          ],
        );
      },
    ),
  );
}

class _GuideHero extends StatelessWidget {
  const _GuideHero({required this.farm, required this.selectedSoilType});

  final PalmFarm farm;
  final String selectedSoilType;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(20, 19, 20, 18),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [SawitQColors.forest, SawitQColors.leaf],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(24),
      boxShadow: [
        BoxShadow(
          color: SawitQColors.forest.withValues(alpha: .14),
          blurRadius: 18,
          offset: const Offset(0, 8),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'PANDUAN PEMUPUKAN',
          style: TextStyle(
            color: Colors.white70,
            fontSize: 11,
            letterSpacing: 1.1,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Standar dosis per umur tanaman',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          farm.name,
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
        const SizedBox(height: 13),
        Wrap(
          spacing: 8,
          runSpacing: 7,
          children: [
            _Badge(
              'Standar ${selectedSoilType == 'peat' ? 'tanah gambut' : 'tanah mineral'}',
            ),
            _Badge('${formatThousands(farm.normalCount)} pokok normal'),
            _Badge(
              farm.plantingYear == null
                  ? 'Umur belum diisi'
                  : 'Tanam ${farm.plantingYear}',
            ),
          ],
        ),
      ],
    ),
  );
}

class _Badge extends StatelessWidget {
  const _Badge(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Chip(
    label: Text(label),
    visualDensity: VisualDensity.compact,
    backgroundColor: const Color(0xFFEAF2EB),
    side: BorderSide(color: Colors.white.withValues(alpha: 0.5)),
    labelStyle: const TextStyle(
      color: SawitQColors.forest,
      fontSize: 11,
      fontWeight: FontWeight.w700,
    ),
  );
}

class _FertilizerGuideTypeSelector extends StatelessWidget {
  const _FertilizerGuideTypeSelector({
    required this.selectedType,
    required this.onChanged,
  });

  final _FertilizerGuideType selectedType;
  final ValueChanged<_FertilizerGuideType> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(
        'Jenis panduan',
        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 9),
      Row(
        children: [
          Expanded(
            child: _GuideTypeOption(
              title: 'Pupuk tunggal',
              subtitle: 'Dosis per unsur',
              icon: Icons.science_outlined,
              selected: selectedType == _FertilizerGuideType.single,
              onTap: () => onChanged(_FertilizerGuideType.single),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _GuideTypeOption(
              title: 'Pupuk majemuk NPK',
              subtitle: 'Panduan formula NPK',
              icon: Icons.grass_rounded,
              selected: selectedType == _FertilizerGuideType.npk,
              onTap: () => onChanged(_FertilizerGuideType.npk),
            ),
          ),
        ],
      ),
    ],
  );
}

class _GuideTypeOption extends StatelessWidget {
  const _GuideTypeOption({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? SawitQColors.paleGreen : SawitQColors.surface,
    borderRadius: BorderRadius.circular(16),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        constraints: const BoxConstraints(minHeight: 82),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? SawitQColors.leaf : SawitQColors.border,
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 20,
              color: selected ? SawitQColors.forest : SawitQColors.mutedText,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selected ? SawitQColors.forest : SawitQColors.text,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: SawitQColors.mutedText,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _NpkGuideCard extends StatelessWidget {
  const _NpkGuideCard({required this.soilType, required this.farmAgeBand});

  final String soilType;
  final String? farmAgeBand;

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
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: SawitQColors.paleGreen,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.grass_rounded,
                  color: SawitQColors.forest,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Panduan pupuk NPK sawit',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${soilType == 'peat' ? 'Tanah gambut' : 'Tanah mineral'}${farmAgeBand == null ? '' : ' · umur $farmAgeBand tahun'}',
                      style: const TextStyle(
                        color: SawitQColors.mutedText,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Dosis pupuk majemuk (${soilType == 'peat' ? 'tanah gambut' : 'tanah mineral'})',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            farmAgeBand == null
                ? 'Acuan per waktu aplikasi; satuan gram per pokok.'
                : 'Umur kebun saat ini: $farmAgeBand tahun · satuan gram per pokok.',
            style: const TextStyle(color: SawitQColors.mutedText, fontSize: 11),
          ),
          const SizedBox(height: 12),
          NpkDoseReferenceTable(isPeat: soilType == 'peat'),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: SawitQColors.orangeSoft,
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Text(
              'Tabel ini mengikuti gambar acuan yang diberikan dan bersifat referensi, bukan rekomendasi universal. Cocokkan dengan label produk, analisis tanah/daun, kondisi kebun, dan saran agronom setempat. Masukkan dosis yang sudah dipilih pada halaman kalkulator NPK.',
              style: TextStyle(fontSize: 11, height: 1.4),
            ),
          ),
        ],
      ),
    ),
  );
}

class _SoilTypeSelector extends StatelessWidget {
  const _SoilTypeSelector({
    required this.selectedSoilType,
    required this.farmSoilType,
    required this.onChanged,
  });

  final String selectedSoilType;
  final String farmSoilType;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: SawitQColors.surface,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: SawitQColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Pilih jenis tanah',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          selectedSoilType == farmSoilType
              ? 'Menampilkan standar sesuai data kebun.'
              : 'Mode referensi — tanah kebun tidak diubah.',
          style: const TextStyle(color: SawitQColors.mutedText, fontSize: 11),
        ),
        const SizedBox(height: 12),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(
              value: 'mineral',
              label: Text('Mineral'),
              icon: Icon(Icons.landscape_outlined),
            ),
            ButtonSegment(
              value: 'peat',
              label: Text('Gambut'),
              icon: Icon(Icons.water_drop_outlined),
            ),
          ],
          showSelectedIcon: false,
          selected: {selectedSoilType},
          onSelectionChanged: (selection) => onChanged(selection.first),
        ),
      ],
    ),
  );
}

class _GuideSectionHeading extends StatelessWidget {
  const _GuideSectionHeading({
    required this.soilType,
    required this.bandCount,
    required this.farmAgeBand,
  });

  final String soilType;
  final int bandCount;
  final String? farmAgeBand;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Dosis berdasarkan umur',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 3),
            Text(
              '${soilType == 'peat' ? 'Tanah gambut' : 'Tanah mineral'} · $bandCount kelompok umur',
              style: const TextStyle(
                color: SawitQColors.mutedText,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
      if (farmAgeBand != null)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: SawitQColors.paleGreen,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            'Kebun: $farmAgeBand th',
            style: const TextStyle(
              color: SawitQColors.forest,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
    ],
  );
}

class _ReferenceNotice extends StatelessWidget {
  const _ReferenceNotice();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: SawitQColors.paleGreen,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: SawitQColors.leaf.withValues(alpha: 0.12)),
    ),
    child: const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline, color: SawitQColors.forest),
        SizedBox(width: 10),
        Expanded(
          child: Text(
            'Angka ini hanya acuan indikatif dari gambar sumber dan belum '
            'divalidasi agronom. Sesuaikan dengan analisis tanah/daun, kondisi '
            'tanaman, serta rekomendasi agronom setempat.',
            style: TextStyle(color: SawitQColors.text, height: 1.4),
          ),
        ),
      ],
    ),
  );
}

class _AgeBandCard extends StatelessWidget {
  const _AgeBandCard({
    required this.band,
    required this.rates,
    required this.isFarmAge,
  });

  final FertilizerGuideAgeBand band;
  final List<FertilizerGuideRate> rates;
  final bool isFarmAge;

  @override
  Widget build(BuildContext context) {
    final semesterTotalPerPalm = rates.fold<double>(
      0,
      (total, rate) =>
          total + rate.semester1KgPerPalm + rate.semester2KgPerPalm,
    );
    final printedTotalDiffers =
        (semesterTotalPerPalm - band.annualTotalKg).abs() >= 0.001;
    return Card(
      margin: EdgeInsets.zero,
      color: SawitQColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: isFarmAge ? SawitQColors.leaf : SawitQColors.border,
          width: isFarmAge ? 1.5 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Umur ${band.ageBand} tahun',
                    style: const TextStyle(
                      color: SawitQColors.text,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (isFarmAge) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: SawitQColors.paleGreen,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'UMUR KEBUN',
                      style: TextStyle(
                        color: SawitQColors.forest,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        letterSpacing: .3,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${formatThousands(semesterTotalPerPalm, decimals: 2)} kg/pokok/tahun',
                      style: const TextStyle(
                        color: SawitQColors.forest,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Text(
                      'jumlah dosis Smt. 1 + 2',
                      style: TextStyle(
                        color: SawitQColors.mutedText,
                        fontSize: 9,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            if (printedTotalDiffers) ...[
              const SizedBox(height: 7),
              Text(
                'Catatan sumber: total tercetak ${formatThousands(band.annualTotalKg, decimals: 2)} kg/pokok/tahun.',
                style: const TextStyle(
                  color: SawitQColors.mutedText,
                  fontSize: 10,
                ),
              ),
            ],
            const SizedBox(height: 12),
            const Row(
              children: [
                Expanded(child: Text('PUPUK', style: _tableHeaderStyle)),
                SizedBox(
                  width: 59,
                  child: Text(
                    'Smt. 1',
                    textAlign: TextAlign.end,
                    style: _tableHeaderStyle,
                  ),
                ),
                SizedBox(width: 8),
                SizedBox(
                  width: 59,
                  child: Text(
                    'Smt. 2',
                    textAlign: TextAlign.end,
                    style: _tableHeaderStyle,
                  ),
                ),
                SizedBox(width: 8),
                SizedBox(
                  width: 65,
                  child: Text(
                    'Tahun',
                    textAlign: TextAlign.end,
                    style: _tableHeaderStyle,
                  ),
                ),
              ],
            ),
            const Divider(height: 12),
            for (final rate in rates)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        rate.fertilizerName,
                        style: const TextStyle(
                          color: SawitQColors.text,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 59,
                      child: Text(
                        '${formatThousands(rate.semester1KgPerPalm, decimals: 3)} kg',
                        textAlign: TextAlign.end,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 59,
                      child: Text(
                        '${formatThousands(rate.semester2KgPerPalm, decimals: 3)} kg',
                        textAlign: TextAlign.end,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 65,
                      child: Text(
                        '${formatThousands(rate.semester1KgPerPalm + rate.semester2KgPerPalm, decimals: 3)} kg',
                        textAlign: TextAlign.end,
                        style: const TextStyle(
                          color: SawitQColors.forest,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 4),
            const Text(
              'kg per pokok · dosis tahunan adalah jumlah Semester 1 + 2',
              style: TextStyle(color: SawitQColors.mutedText, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

const _tableHeaderStyle = TextStyle(
  color: SawitQColors.mutedText,
  fontSize: 9,
  fontWeight: FontWeight.w700,
);

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry, required this.error});

  final VoidCallback onRetry;
  final Object? error;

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
            'Panduan belum dapat dimuat',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          const Text(
            'Pastikan migration fertilizer guides sudah diterapkan dan '
            'koneksi Supabase tersedia.',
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
