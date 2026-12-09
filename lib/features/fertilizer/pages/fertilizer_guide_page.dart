import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../theme/sawitq_theme.dart';
import '../../farms/models/palm_farm.dart';
import '../../shared/utils/number_format.dart';
import '../data/fertilizer_guide_repository.dart';
import '../models/fertilizer_guide.dart';
import 'fertilizer_calculator_page.dart';

class FertilizerGuidePage extends StatefulWidget {
  const FertilizerGuidePage({required this.farm, super.key});

  final PalmFarm farm;

  @override
  State<FertilizerGuidePage> createState() => _FertilizerGuidePageState();
}

class _FertilizerGuidePageState extends State<FertilizerGuidePage> {
  late Future<FertilizerGuideData> _guideFuture;

  String get _soilType => widget.farm.soilType;

  @override
  void initState() {
    super.initState();
    _guideFuture = _loadGuide();
  }

  Future<FertilizerGuideData> _loadGuide() =>
      FertilizerGuideRepository(Supabase.instance.client).fetchGuide(_soilType);

  void _reload() => setState(() => _guideFuture = _loadGuide());

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Panduan dosis pupuk')),
    body: FutureBuilder<FertilizerGuideData>(
      future: _guideFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _LoadError(onRetry: _reload, error: snapshot.error);
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final data = snapshot.data!;
        if (data.ageBands.isEmpty) {
          return _LoadError(onRetry: _reload, error: 'Data panduan kosong.');
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            _FarmSummary(farm: widget.farm, soilType: _soilType),
            const SizedBox(height: 14),
            const _ReferenceNotice(),
            const SizedBox(height: 18),
            for (final band in data.ageBands) ...[
              _AgeBandCard(
                band: band,
                rates: data.rates
                    .where((rate) => rate.ageBandId == band.id)
                    .toList(),
              ),
              const SizedBox(height: 12),
            ],
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => FertilizerCalculatorPage(farm: widget.farm),
                ),
              ),
              icon: const Icon(Icons.calculate_outlined),
              label: const Text('Hitung kebutuhan kebun ini'),
            ),
            const SizedBox(height: 10),
            const Text(
              'Sumber: transkripsi tabel rekomendasi pemupukan pada gambar '
              'panduan yang diberikan. Periksa kondisi kebun dan label produk '
              'sebelum aplikasi.',
              style: TextStyle(color: SawitQColors.mutedText, fontSize: 12),
            ),
          ],
        );
      },
    ),
  );
}

class _FarmSummary extends StatelessWidget {
  const _FarmSummary({required this.farm, required this.soilType});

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
          'PANDUAN KEBUN',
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
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          children: [
            _Badge(soilType == 'peat' ? 'Tanah gambut' : 'Tanah mineral'),
            _Badge('${formatThousands(farm.normalCount)} pokok normal'),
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
    backgroundColor: Colors.white.withValues(alpha: 0.13),
    side: BorderSide.none,
    labelStyle: const TextStyle(color: Colors.white, fontSize: 12),
  );
}

class _ReferenceNotice extends StatelessWidget {
  const _ReferenceNotice();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: SawitQColors.orangeSoft,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: SawitQColors.orange.withValues(alpha: 0.3)),
    ),
    child: const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline, color: SawitQColors.orangeDark),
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
  const _AgeBandCard({required this.band, required this.rates});

  final FertilizerGuideAgeBand band;
  final List<FertilizerGuideRate> rates;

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
              Text(
                'Total acuan ${formatThousands(band.annualTotalKg, decimals: 2)} kg/pokok/tahun',
                style: const TextStyle(
                  color: SawitQColors.forest,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Row(
            children: [
              Expanded(
                child: Text(
                  'PUPUK',
                  style: TextStyle(
                    color: SawitQColors.mutedText,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              SizedBox(
                width: 76,
                child: Text(
                  'Semester 1',
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    color: SawitQColors.mutedText,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              SizedBox(width: 10),
              SizedBox(
                width: 76,
                child: Text(
                  'Semester 2',
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    color: SawitQColors.mutedText,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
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
                    width: 76,
                    child: Text(
                      '${formatThousands(rate.semester1KgPerPalm, decimals: 3)} kg',
                      textAlign: TextAlign.end,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 76,
                    child: Text(
                      '${formatThousands(rate.semester2KgPerPalm, decimals: 3)} kg',
                      textAlign: TextAlign.end,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 4),
          const Text(
            'Dosis per pokok untuk setiap semester',
            style: TextStyle(color: SawitQColors.mutedText, fontSize: 11),
          ),
        ],
      ),
    ),
  );
}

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
