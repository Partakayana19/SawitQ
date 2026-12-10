import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../theme/sawitq_theme.dart';
import '../../shared/utils/supabase_error_message.dart';
import '../../panen/pages/farm_harvest_page.dart';
import '../../perawatan/pages/farm_care_page.dart';
import '../data/farm_repository.dart';
import '../models/palm_farm.dart';
import '../../fertilizer/pages/fertilizer_guide_page.dart';
import 'farm_boundary_page.dart';
import 'farm_documents_page.dart';
import 'sisipan_planting_page.dart';

class FarmDetailPage extends StatefulWidget {
  const FarmDetailPage({required this.farm, super.key});

  final PalmFarm farm;

  @override
  State<FarmDetailPage> createState() => _FarmDetailPageState();
}

class _FarmDetailPageState extends State<FarmDetailPage> {
  late final FarmRepository _repository;
  late PalmFarm _farm;
  bool _isUpdatingYear = false;

  @override
  void initState() {
    super.initState();
    _farm = widget.farm;
    _repository = FarmRepository(Supabase.instance.client);
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => page));
    if (!mounted) return;
    try {
      final updated = await _repository.fetchById(_farm.id);
      if (mounted) setState(() => _farm = updated);
    } catch (_) {
      // Keep the last loaded farm details visible if a refresh fails.
    }
  }

  Future<void> _setPlantingYear() async {
    final year = await showDialog<int>(
      context: context,
      builder: (context) =>
          _PlantingYearDialog(initialYear: _farm.plantingYear),
    );
    if (year == null) return;
    setState(() => _isUpdatingYear = true);
    try {
      await _repository.updatePlantingYear(_farm.id, year);
      final updated = await _repository.fetchById(_farm.id);
      if (!mounted) return;
      setState(() {
        _farm = updated;
        _isUpdatingYear = false;
      });
      _message('Tahun tanam berhasil diperbarui.');
    } catch (error) {
      if (!mounted) return;
      setState(() => _isUpdatingYear = false);
      _message(
        'Tahun tanam gagal diperbarui: ${userFacingSupabaseError(error)}',
      );
    }
  }

  void _message(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detail Kebun')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [SawitQColors.forest, SawitQColors.leaf],
                    ),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.forest_rounded,
                        color: SawitQColors.orange,
                        size: 28,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _farm.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            color: Color(0xFFDCE9DF),
                            size: 16,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              _farm.address,
                              style: const TextStyle(
                                color: Color(0xFFDCE9DF),
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          _HeaderMetric(
                            '${(_farm.measuredAreaHectares ?? _farm.areaHectares).toStringAsFixed(2)} ha',
                            _farm.measuredAreaHectares == null
                                ? 'Luas tercatat'
                                : 'Luas terukur',
                          ),
                          const SizedBox(width: 24),
                          _HeaderMetric('${_farm.totalPalms}', 'Total pokok'),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _farm.plantingYear == null
                        ? SawitQColors.orangeSoft
                        : SawitQColors.paleGreen,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _farm.plantingYear == null
                            ? Icons.info_outline
                            : Icons.timelapse_rounded,
                        color: _farm.plantingYear == null
                            ? SawitQColors.orangeDark
                            : SawitQColors.forest,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _farm.plantingYear == null
                              ? 'Tahun tanam pertama belum dilengkapi.'
                              : 'Tanam ${_farm.plantingYear} • umur tanaman utama ${_farm.ageYears} tahun',
                          style: TextStyle(
                            color: _farm.plantingYear == null
                                ? SawitQColors.orangeDark
                                : SawitQColors.forest,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _isUpdatingYear ? null : _setPlantingYear,
                        child: Text(_isUpdatingYear ? 'Menyimpan' : 'Ubah'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 23),
                const Text(
                  'Data kebun',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 11),
                _FarmFeatureTile(
                  icon: Icons.map_outlined,
                  title: 'Tandai lokasi & ukur luas',
                  subtitle: _farm.measuredAreaHectares == null
                      ? 'Tandai batas di peta atau ukur sambil berjalan dengan GPS'
                      : 'Luas terukur ${_farm.measuredAreaHectares!.toStringAsFixed(3)} ha • ubah batas kebun',
                  onTap: () => _open(FarmBoundaryPage(farm: _farm)),
                ),
                _FarmFeatureTile(
                  icon: Icons.folder_copy_outlined,
                  title: 'Dokumen kebun',
                  subtitle:
                      'Arsip privat surat tanah, kwitansi, dan dokumen pembelian',
                  onTap: () => _open(FarmDocumentsPage(farm: _farm)),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Aktivitas kebun',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 11),
                _FarmFeatureTile(
                  icon: Icons.spa_outlined,
                  title: 'Sisipan & umur tanaman',
                  subtitle:
                      '${_farm.sisipanCount} pokok sisipan • catat tahun tanam per batch',
                  accent: SawitQColors.orange,
                  onTap: () => _open(SisipanPlantingPage(farm: _farm)),
                ),
                _FarmFeatureTile(
                  icon: Icons.grass,
                  title: 'Perawatan Kebun',
                  subtitle: 'Pemupukan, penyemprotan, kastrasi, sanitasi',
                  onTap: () => _open(FarmCarePage(farm: _farm)),
                ),
                _FarmFeatureTile(
                  icon: Icons.calculate_rounded,
                  title: 'Panduan & kalkulator pemupukan',
                  subtitle:
                      '${_farm.soilType == 'peat' ? 'Tanah gambut' : 'Tanah mineral'} • dosis disesuaikan umur dan jumlah pokok',
                  accent: SawitQColors.orange,
                  onTap: () => _open(FertilizerGuidePage(farm: _farm)),
                ),
                _FarmFeatureTile(
                  icon: Icons.agriculture_outlined,
                  title: 'Pengelolaan panen TBS',
                  subtitle: 'Timbang TPH, Bagi Rata, dan Bagi Tandan',
                  accent: SawitQColors.orange,
                  onTap: () => _open(FarmHarvestPage(farm: _farm)),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Komposisi pokok',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _CountBadge('Normal', _farm.normalCount),
                    _CountBadge('Abnormal', _farm.abnormalCount),
                    _CountBadge('Sisipan', _farm.sisipanCount, orange: true),
                    _CountBadge('Sawit jantan', _farm.sawitJantanCount),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HeaderMetric extends StatelessWidget {
  const _HeaderMetric(this.value, this.label);

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        value,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 17,
          fontWeight: FontWeight.w800,
        ),
      ),
      const SizedBox(height: 3),
      Text(
        label,
        style: const TextStyle(color: Color(0xFFDCE9DF), fontSize: 10),
      ),
    ],
  );
}

class _FarmFeatureTile extends StatelessWidget {
  const _FarmFeatureTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.accent = SawitQColors.forest,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color accent;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 9),
    child: ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 6),
      leading: CircleAvatar(
        backgroundColor: accent == SawitQColors.orange
            ? SawitQColors.orangeSoft
            : SawitQColors.paleGreen,
        child: Icon(
          icon,
          color: accent == SawitQColors.orange
              ? SawitQColors.orangeDark
              : accent,
        ),
      ),
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(fontSize: 11, height: 1.4),
      ),
      trailing: const Icon(Icons.chevron_right_rounded),
    ),
  );
}

class _CountBadge extends StatelessWidget {
  const _CountBadge(this.label, this.count, {this.orange = false});

  final String label;
  final int count;
  final bool orange;

  @override
  Widget build(BuildContext context) => Chip(
    label: Text('$label • $count'),
    backgroundColor: orange ? SawitQColors.orangeSoft : SawitQColors.paleGreen,
    side: BorderSide.none,
    labelStyle: TextStyle(
      color: orange ? SawitQColors.orangeDark : SawitQColors.forest,
      fontSize: 11,
      fontWeight: FontWeight.w700,
    ),
  );
}

class _PlantingYearDialog extends StatefulWidget {
  const _PlantingYearDialog({required this.initialYear});

  final int? initialYear;

  @override
  State<_PlantingYearDialog> createState() => _PlantingYearDialogState();
}

class _PlantingYearDialogState extends State<_PlantingYearDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.initialYear?.toString() ?? '',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String? _validate(String? value) {
    final year = int.tryParse(value?.trim() ?? '');
    if (year == null || year < 1900 || year > DateTime.now().year) {
      return 'Masukkan tahun 1900–${DateTime.now().year}.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Tahun tanam pertama'),
    content: TextFormField(
      controller: _controller,
      autofocus: true,
      keyboardType: TextInputType.number,
      decoration: const InputDecoration(labelText: 'Tahun tanam'),
      validator: _validate,
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(
        onPressed: () {
          final year = int.tryParse(_controller.text.trim());
          final error = _validate(_controller.text);
          if (error == null && year != null) Navigator.pop(context, year);
        },
        child: const Text('Simpan'),
      ),
    ],
  );
}
