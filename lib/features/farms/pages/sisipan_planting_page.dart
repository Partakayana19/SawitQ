import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../theme/sawitq_theme.dart';
import '../../shared/utils/supabase_error_message.dart';
import '../../shared/utils/number_format.dart';
import '../data/farm_repository.dart';
import '../models/palm_farm.dart';

class SisipanPlantingPage extends StatefulWidget {
  const SisipanPlantingPage({required this.farm, super.key});

  final PalmFarm farm;

  @override
  State<SisipanPlantingPage> createState() => _SisipanPlantingPageState();
}

class _SisipanPlantingPageState extends State<SisipanPlantingPage> {
  late final FarmRepository _repository;
  late PalmFarm _farm;
  List<FarmSisipanBatch> _batches = const [];
  int _legacyCount = 0;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _farm = widget.farm;
    _repository = FarmRepository(Supabase.instance.client);
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final results = await Future.wait([
        _repository.fetchById(_farm.id),
        _repository.fetchSisipanBatches(_farm.id),
      ]);
      final updatedFarm = results[0] as PalmFarm;
      final batches = results[1] as List<FarmSisipanBatch>;
      final batchTotal = batches.fold<int>(
        0,
        (total, batch) => total + batch.count,
      );
      if (!mounted) return;
      setState(() {
        _farm = updatedFarm;
        _batches = batches;
        _legacyCount = (updatedFarm.sisipanCount - batchTotal).clamp(
          0,
          1 << 31,
        );
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage =
            'Riwayat sisipan belum dapat dimuat. Terapkan migration terbaru.';
      });
    }
  }

  Future<void> _addBatch() async {
    final minimumYear = _farm.plantingYear;
    if (minimumYear == null) {
      _message('Isi tahun tanam pertama sebelum menambahkan sisipan.');
      return;
    }
    final draft = await showModalBottomSheet<_SisipanDraft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _SisipanFormSheet(minimumYear: minimumYear),
    );
    if (draft == null || !mounted) return;
    try {
      await _repository.addSisipanBatch(
        farmId: _farm.id,
        plantedYear: draft.year,
        count: draft.count,
      );
      await _load();
      if (mounted) {
        _message('Data sisipan tahun ${draft.year} berhasil disimpan.');
      }
    } catch (error) {
      if (mounted) {
        _message('Gagal menyimpan sisipan: ${userFacingSupabaseError(error)}');
      }
    }
  }

  Future<void> _deleteBatch(FarmSisipanBatch batch) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus catatan sisipan?'),
        content: Text(
          'Catatan ${batch.count} pokok pada ${batch.plantedYear} akan dihapus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _repository.deleteSisipanBatch(batch.id);
      await _load();
      if (mounted) _message('Catatan sisipan dihapus.');
    } catch (error) {
      if (mounted) {
        _message('Sisipan gagal dihapus: ${userFacingSupabaseError(error)}');
      }
    }
  }

  Future<void> _editBatch(FarmSisipanBatch batch) async {
    final minimumYear = _farm.plantingYear;
    if (minimumYear == null) return;
    final draft = await showModalBottomSheet<_SisipanDraft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) =>
          _SisipanFormSheet(minimumYear: minimumYear, initial: batch),
    );
    if (draft == null || !mounted) return;
    try {
      await _repository.updateSisipanBatch(
        batchId: batch.id,
        plantedYear: draft.year,
        count: draft.count,
      );
      await _load();
      if (mounted) _message('Batch sisipan berhasil diperbarui.');
    } catch (error) {
      if (mounted) {
        _message('Gagal mengubah sisipan: ${userFacingSupabaseError(error)}');
      }
    }
  }

  void _message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sisipan & Umur Tanaman')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                children: [
                  _SisipanOverview(farm: _farm),
                  const SizedBox(height: 15),
                  SizedBox(
                    height: 50,
                    child: FilledButton.icon(
                      onPressed: _farm.plantingYear == null ? null : _addBatch,
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Tambah tahun sisipan'),
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'Riwayat penanaman sisipan',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  if (_legacyCount > 0)
                    _LegacySisipanNotice(count: _legacyCount),
                  if (_isLoading)
                    const Padding(
                      padding: EdgeInsets.all(28),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_errorMessage != null)
                    _SisipanError(message: _errorMessage!, onRetry: _load)
                  else if (_batches.isEmpty && _legacyCount == 0)
                    const _EmptySisipan()
                  else
                    ..._batches.map(
                      (batch) => _SisipanBatchCard(
                        batch: batch,
                        onEdit: () => _editBatch(batch),
                        onDelete: () => _deleteBatch(batch),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SisipanOverview extends StatelessWidget {
  const _SisipanOverview({required this.farm});

  final PalmFarm farm;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: SawitQColors.paleGreen,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      children: [
        const CircleAvatar(
          backgroundColor: SawitQColors.orange,
          child: Icon(Icons.spa_outlined, color: Colors.white),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                farm.name,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                farm.plantingYear == null
                    ? 'Tahun tanam pertama belum dilengkapi'
                    : 'Pokok utama ditanam ${farm.plantingYear} • umur ${farm.ageYears} tahun',
                style: const TextStyle(
                  fontSize: 11,
                  color: SawitQColors.mutedText,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                '${farm.sisipanCount} pokok sisipan tercatat',
                style: const TextStyle(
                  color: SawitQColors.forest,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _LegacySisipanNotice extends StatelessWidget {
  const _LegacySisipanNotice({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: SawitQColors.orangeSoft,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Text(
      '$count pokok sisipan lama belum memiliki tahun tanam. Tambahkan catatan sisipan baru agar umur tiap batch tercatat.',
      style: const TextStyle(
        color: SawitQColors.orangeDark,
        fontSize: 11,
        height: 1.45,
      ),
    ),
  );
}

class _SisipanBatchCard extends StatelessWidget {
  const _SisipanBatchCard({
    required this.batch,
    required this.onEdit,
    required this.onDelete,
  });

  final FarmSisipanBatch batch;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(17),
      border: Border.all(color: SawitQColors.border),
    ),
    child: Row(
      children: [
        const CircleAvatar(
          backgroundColor: SawitQColors.paleGreen,
          child: Icon(Icons.spa_outlined, color: SawitQColors.forest),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tahun tanam ${batch.plantedYear}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                '${formatThousands(batch.count)} pokok • umur ${batch.ageYears} tahun',
                style: const TextStyle(
                  color: SawitQColors.mutedText,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Edit batch sisipan',
          onPressed: onEdit,
          icon: const Icon(Icons.edit_outlined),
          color: SawitQColors.forest,
        ),
        IconButton(
          tooltip: 'Hapus batch sisipan',
          onPressed: onDelete,
          icon: const Icon(Icons.delete_outline_rounded),
          color: SawitQColors.orangeDark,
        ),
      ],
    ),
  );
}

class _EmptySisipan extends StatelessWidget {
  const _EmptySisipan();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(26),
    child: Column(
      children: [
        Icon(Icons.spa_outlined, size: 36, color: SawitQColors.leaf),
        SizedBox(height: 10),
        Text('Belum ada batch sisipan'),
      ],
    ),
  );
}

class _SisipanError extends StatelessWidget {
  const _SisipanError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(message, textAlign: TextAlign.center),
      TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
    ],
  );
}

class _SisipanDraft {
  const _SisipanDraft({required this.year, required this.count});

  final int year;
  final int count;
}

class _SisipanFormSheet extends StatefulWidget {
  const _SisipanFormSheet({required this.minimumYear, this.initial});

  final int minimumYear;
  final FarmSisipanBatch? initial;

  @override
  State<_SisipanFormSheet> createState() => _SisipanFormSheetState();
}

class _SisipanFormSheetState extends State<_SisipanFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _yearController;
  final _countController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _yearController = TextEditingController(
      text:
          widget.initial?.plantedYear.toString() ??
          DateTime.now().year.toString(),
    );
    _countController.text = widget.initial == null
        ? ''
        : formatThousands(widget.initial!.count);
  }

  @override
  void dispose() {
    _yearController.dispose();
    _countController.dispose();
    super.dispose();
  }

  String? _validateYear(String? value) {
    final year = int.tryParse(value?.trim() ?? '');
    if (year == null ||
        year < widget.minimumYear ||
        year > DateTime.now().year) {
      return 'Tahun harus ${widget.minimumYear}–${DateTime.now().year}.';
    }
    return null;
  }

  String? _validateCount(String? value) {
    final count = parseGroupedInt(value ?? '');
    if (count == null || count <= 0 || count > 2147483647) {
      return 'Masukkan jumlah di atas 0 dan maksimal 2.147.483.647.';
    }
    return null;
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      _SisipanDraft(
        year: int.parse(_yearController.text.trim()),
        count: parseGroupedInt(_countController.text)!,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .8,
      ),
      decoration: const BoxDecoration(
        color: SawitQColors.canvas,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 26),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.initial == null ? 'Tambah sisipan' : 'Edit sisipan',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              const Text(
                'Setiap batch sisipan dicatat dengan tahun tanamnya sendiri.',
                style: TextStyle(color: SawitQColors.mutedText, fontSize: 12),
              ),
              const SizedBox(height: 17),
              TextFormField(
                controller: _yearController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Tahun tanam sisipan',
                ),
                validator: _validateYear,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _countController,
                inputFormatters: const [ThousandsInputFormatter()],
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Jumlah pokok sisipan',
                ),
                validator: _validateCount,
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 50,
                child: FilledButton.icon(
                  onPressed: _save,
                  icon: const Icon(Icons.save_outlined),
                  label: Text(
                    widget.initial == null
                        ? 'Simpan sisipan'
                        : 'Simpan perubahan',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
