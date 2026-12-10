import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../farms/models/palm_farm.dart';
import '../../shared/utils/supabase_error_message.dart';
import '../../shared/utils/number_format.dart';
import '../../../theme/sawitq_theme.dart';
import '../data/farm_harvest_repository.dart';
import '../models/farm_harvest_record.dart';

String _formatPeriod(DateTime start, DateTime end) {
  String formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/${date.year}';
  if (start.year == end.year &&
      start.month == end.month &&
      start.day == end.day) {
    return formatDate(start);
  }
  return '${formatDate(start)} – ${formatDate(end)}';
}

class FarmHarvestPage extends StatefulWidget {
  const FarmHarvestPage({required this.farm, super.key});

  final PalmFarm farm;

  @override
  State<FarmHarvestPage> createState() => _FarmHarvestPageState();
}

class _FarmHarvestPageState extends State<FarmHarvestPage> {
  late final FarmHarvestRepository _repository;
  List<FarmHarvestRecord> _records = const [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _repository = FarmHarvestRepository(Supabase.instance.client);
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final records = await _repository.fetchForFarm(widget.farm.id);
      if (!mounted) return;
      setState(() {
        _records = records;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage =
            'Data panen belum dapat dimuat. Terapkan migration terbaru.';
      });
    }
  }

  Future<void> _addHarvest() async {
    final draft = await showModalBottomSheet<_HarvestDraft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const _HarvestFormSheet(),
    );
    if (draft == null || !mounted) return;
    try {
      await _repository.create(
        farmId: widget.farm.id,
        periodStartDate: draft.periodStartDate,
        periodEndDate: draft.periodEndDate,
        method: draft.method,
        tphName: draft.tphName,
        weightKg: draft.weightKg,
        bunchCount: draft.bunchCount,
        shareCount: draft.shareCount,
        notes: draft.notes,
      );
      await _load();
      if (mounted) _message('Catatan panen berhasil disimpan.');
    } catch (error) {
      if (mounted) {
        _message('Gagal menyimpan panen: ${userFacingSupabaseError(error)}');
      }
    }
  }

  Future<void> _editHarvest(FarmHarvestRecord record) async {
    final draft = await showModalBottomSheet<_HarvestDraft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _HarvestFormSheet(initial: record),
    );
    if (draft == null || !mounted) return;
    try {
      await _repository.update(
        recordId: record.id,
        periodStartDate: draft.periodStartDate,
        periodEndDate: draft.periodEndDate,
        method: draft.method,
        tphName: draft.tphName,
        weightKg: draft.weightKg,
        bunchCount: draft.bunchCount,
        shareCount: draft.shareCount,
        notes: draft.notes,
      );
      await _load();
      if (mounted) _message('Catatan panen berhasil diperbarui.');
    } catch (error) {
      if (mounted) {
        _message('Gagal mengubah panen: ${userFacingSupabaseError(error)}');
      }
    }
  }

  Future<void> _deleteHarvest(FarmHarvestRecord record) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            color: const Color(0xFFFFECE4),
            borderRadius: BorderRadius.circular(18),
          ),
          child: const Icon(
            Icons.delete_outline_rounded,
            color: SawitQColors.orangeDark,
          ),
        ),
        title: const Text('Hapus catatan panen?'),
        content: Text(
          '${record.method.label} · ${_formatPeriod(record.periodStartDate, record.periodEndDate)} akan dihapus permanen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: SawitQColors.orangeDark,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            icon: const Icon(Icons.delete_forever_outlined),
            label: const Text('Hapus catatan'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _repository.delete(record.id);
      await _load();
      if (mounted) _message('Catatan panen dihapus.');
    } catch (error) {
      if (mounted) {
        _message('Gagal menghapus panen: ${userFacingSupabaseError(error)}');
      }
    }
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pengelolaan Panen TBS')),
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
                  _HarvestHeader(farm: widget.farm),
                  const SizedBox(height: 17),
                  _FarmBjrSummary(records: _records),
                  const SizedBox(height: 17),
                  SizedBox(
                    height: 50,
                    child: FilledButton.icon(
                      onPressed: _addHarvest,
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Catat panen TBS'),
                    ),
                  ),
                  const SizedBox(height: 23),
                  const Text(
                    'Catatan panen',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  if (_isLoading)
                    const Padding(
                      padding: EdgeInsets.all(28),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_errorMessage != null)
                    _HarvestError(message: _errorMessage!, onRetry: _load)
                  else if (_records.isEmpty)
                    const _EmptyHarvest()
                  else
                    ..._records.map(
                      (record) => _HarvestRecordCard(
                        record: record,
                        onEdit: () => _editHarvest(record),
                        onDelete: () => _deleteHarvest(record),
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

class _HarvestHeader extends StatelessWidget {
  const _HarvestHeader({required this.farm});

  final PalmFarm farm;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [SawitQColors.forest, SawitQColors.leaf],
      ),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      children: [
        const CircleAvatar(
          backgroundColor: SawitQColors.orange,
          child: Icon(Icons.agriculture_outlined, color: Colors.white),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                farm.name,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${farm.areaHectares.toStringAsFixed(2)} ha • ${farm.totalPalms} pokok',
                style: const TextStyle(color: Color(0xFFDCE9DF), fontSize: 11),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _HarvestRecordCard extends StatelessWidget {
  const _HarvestRecordCard({
    required this.record,
    required this.onEdit,
    required this.onDelete,
  });

  final FarmHarvestRecord record;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final metrics = <Widget>[
      if (record.tphName?.isNotEmpty ?? false)
        _HarvestMetricChip(
          icon: Icons.place_outlined,
          label: 'TPH',
          value: record.tphName!,
        ),
      if (record.weightKg != null)
        _HarvestMetricChip(
          icon: Icons.scale_outlined,
          label: 'Berat TBS',
          value:
              '${formatThousands(record.weightKg!, decimals: record.weightKg! % 1 == 0 ? 0 : 1)} kg',
        ),
      if (record.bunchCount != null)
        _HarvestMetricChip(
          icon: Icons.agriculture_outlined,
          label: 'Tandan',
          value: formatThousands(record.bunchCount!),
        ),
      if (record.averageBunchWeightKg != null)
        _HarvestMetricChip(
          icon: Icons.monitor_weight_outlined,
          label: 'BJR',
          value:
              '${formatThousands(record.averageBunchWeightKg!, decimals: 2)} kg/tandan',
        ),
      if (record.shareCount != null)
        _HarvestMetricChip(
          icon: Icons.groups_outlined,
          label: 'Bagian',
          value: formatThousands(record.shareCount!),
        ),
    ];

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: SawitQColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A174B35),
            blurRadius: 18,
            offset: Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFFF1E6), SawitQColors.orangeSoft],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  record.method == FarmHarvestMethod.timbangTph
                      ? Icons.scale_rounded
                      : Icons.agriculture_rounded,
                  color: SawitQColors.orangeDark,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      record.method.label,
                      style: const TextStyle(
                        color: SawitQColors.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: SawitQColors.paleGreen,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.date_range_rounded,
                            size: 14,
                            color: SawitQColors.forest,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            _formatPeriod(
                              record.periodStartDate,
                              record.periodEndDate,
                            ),
                            style: const TextStyle(
                              color: SawitQColors.forest,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (metrics.isNotEmpty) ...[
            const SizedBox(height: 16),
            Wrap(spacing: 8, runSpacing: 8, children: metrics),
          ],
          if ((record.notes ?? '').isNotEmpty) ...[
            const SizedBox(height: 13),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF6F8F5),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.notes_rounded,
                    size: 17,
                    color: SawitQColors.mutedText,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      record.notes!,
                      style: const TextStyle(
                        color: SawitQColors.mutedText,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 15),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_rounded, size: 17),
                  label: const Text('Edit'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: SawitQColors.forest,
                    side: const BorderSide(color: SawitQColors.border),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline_rounded, size: 18),
                  label: const Text('Hapus'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: SawitQColors.orangeDark,
                    side: const BorderSide(color: Color(0xFFF1D6C9)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmptyHarvest extends StatelessWidget {
  const _EmptyHarvest();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(28),
    child: Column(
      children: [
        Icon(Icons.agriculture_outlined, size: 36, color: SawitQColors.leaf),
        SizedBox(height: 10),
        Text('Belum ada catatan panen TBS'),
      ],
    ),
  );
}

class _HarvestError extends StatelessWidget {
  const _HarvestError({required this.message, required this.onRetry});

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

class _FarmBjrSummary extends StatelessWidget {
  const _FarmBjrSummary({required this.records});

  final List<FarmHarvestRecord> records;

  @override
  Widget build(BuildContext context) {
    final weighingRecords = records
        .where((record) => record.method == FarmHarvestMethod.timbangTph)
        .toList();
    final completeRecords = weighingRecords
        .where((record) => record.averageBunchWeightKg != null)
        .toList();
    final totalBunches = completeRecords.fold<int>(
      0,
      (total, record) => total + record.bunchCount!,
    );
    final totalWeightKg = completeRecords.fold<double>(
      0,
      (total, record) => total + record.weightKg!,
    );
    final averageBunchWeightKg = totalBunches == 0
        ? null
        : totalWeightKg / totalBunches;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: SawitQColors.border),
      ),
      child: Row(
        children: [
          const CircleAvatar(
            backgroundColor: SawitQColors.paleGreen,
            child: Icon(
              Icons.monitor_weight_outlined,
              color: SawitQColors.forest,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'BJR rata-rata kebun',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 3),
                Text(
                  averageBunchWeightKg == null
                      ? 'Isi berat dan jumlah tandan pada timbang TPH.'
                      : '${formatThousands(totalWeightKg, decimals: 1)} kg / ${formatThousands(totalBunches)} tandan',
                  style: const TextStyle(
                    color: SawitQColors.mutedText,
                    fontSize: 11,
                  ),
                ),
                if (weighingRecords.length > completeRecords.length) ...[
                  const SizedBox(height: 3),
                  Text(
                    '${completeRecords.length} dari ${weighingRecords.length} catatan timbang lengkap',
                    style: const TextStyle(
                      color: SawitQColors.orangeDark,
                      fontSize: 11,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            averageBunchWeightKg == null
                ? '--'
                : '${formatThousands(averageBunchWeightKg, decimals: 2)} kg',
            textAlign: TextAlign.end,
            style: const TextStyle(
              color: SawitQColors.forest,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _HarvestDraft {
  const _HarvestDraft({
    required this.periodStartDate,
    required this.periodEndDate,
    required this.method,
    required this.tphName,
    required this.weightKg,
    required this.bunchCount,
    required this.shareCount,
    required this.notes,
  });

  final DateTime periodStartDate;
  final DateTime periodEndDate;
  final FarmHarvestMethod method;
  final String? tphName;
  final double? weightKg;
  final int? bunchCount;
  final int? shareCount;
  final String? notes;
}

class _HarvestFormSheet extends StatefulWidget {
  const _HarvestFormSheet({this.initial});

  final FarmHarvestRecord? initial;

  @override
  State<_HarvestFormSheet> createState() => _HarvestFormSheetState();
}

class _HarvestFormSheetState extends State<_HarvestFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _tphController;
  late final TextEditingController _weightController;
  late final TextEditingController _bunchController;
  late final TextEditingController _shareController;
  late final TextEditingController _notesController;
  late FarmHarvestMethod _method;
  late DateTime _periodStartDate;
  late DateTime _periodEndDate;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _tphController = TextEditingController(text: initial?.tphName ?? '');
    _weightController = TextEditingController(
      text: initial?.weightKg == null
          ? ''
          : formatThousands(initial!.weightKg!, decimals: 2),
    );
    _bunchController = TextEditingController(
      text: initial?.bunchCount == null
          ? ''
          : formatThousands(initial!.bunchCount!),
    );
    _shareController = TextEditingController(
      text: initial?.shareCount == null
          ? ''
          : formatThousands(initial!.shareCount!),
    );
    _notesController = TextEditingController(text: initial?.notes ?? '');
    _method = initial?.method ?? FarmHarvestMethod.timbangTph;
    _periodStartDate = initial?.periodStartDate ?? DateTime.now();
    _periodEndDate = initial?.periodEndDate ?? DateTime.now();
  }

  @override
  void dispose() {
    _tphController.dispose();
    _weightController.dispose();
    _bunchController.dispose();
    _shareController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  String? _requiredText(String? value) =>
      value == null || value.trim().isEmpty ? 'Bagian ini wajib diisi.' : null;

  String? _validateTph(String? value) {
    final requiredError = _requiredText(value);
    if (requiredError != null) return requiredError;
    if (value!.trim().length > 120) return 'Nama TPH maksimal 120 karakter.';
    return null;
  }

  String? _validateNotes(String? value) => (value?.trim().length ?? 0) > 1000
      ? 'Catatan maksimal 1.000 karakter.'
      : null;

  String? _requiredPositiveInt(String? value) {
    final number = parseGroupedInt(value ?? '');
    if (number == null || number <= 0 || number > 2147483647) {
      return 'Masukkan jumlah di atas 0 dan maksimal 2.147.483.647.';
    }
    return null;
  }

  String? _requiredPositiveDouble(String? value) {
    final number = parseGroupedNumber(value ?? '');
    if (number == null || number <= 0 || number > 9999999999.99) {
      return 'Berat harus di atas 0 dan maksimal 9.999.999.999,99 kg.';
    }
    return null;
  }

  String? _validateOptionalInt(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    return _requiredPositiveInt(value);
  }

  Future<void> _pickPeriod() async {
    final selected = await showDateRangePicker(
      context: context,
      initialDateRange: DateTimeRange(
        start: _periodStartDate,
        end: _periodEndDate,
      ),
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (selected != null) {
      setState(() {
        _periodStartDate = selected.start;
        _periodEndDate = selected.end;
      });
    }
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      _HarvestDraft(
        periodStartDate: _periodStartDate,
        periodEndDate: _periodEndDate,
        method: _method,
        tphName: _method == FarmHarvestMethod.timbangTph
            ? _tphController.text.trim()
            : null,
        weightKg: _method == FarmHarvestMethod.timbangTph
            ? parseGroupedNumber(_weightController.text)!
            : null,
        bunchCount:
            _method == FarmHarvestMethod.timbangTph ||
                _method == FarmHarvestMethod.bagiRata ||
                _method == FarmHarvestMethod.bagiTandan
            ? parseGroupedInt(_bunchController.text)!
            : _optionalInt(_bunchController.text),
        shareCount: _method == FarmHarvestMethod.bagiRata
            ? parseGroupedInt(_shareController.text)!
            : null,
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
      ),
    );
  }

  int? _optionalInt(String value) =>
      value.trim().isEmpty ? null : parseGroupedInt(value);

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .9,
        ),
        decoration: const BoxDecoration(
          color: SawitQColors.canvas,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.initial == null
                      ? 'Catat periode panen'
                      : 'Edit periode panen',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<FarmHarvestMethod>(
                  initialValue: _method,
                  decoration: const InputDecoration(
                    labelText: 'Metode panen',
                    prefixIcon: Icon(Icons.agriculture_outlined),
                  ),
                  items: FarmHarvestMethod.values
                      .map(
                        (method) => DropdownMenuItem(
                          value: method,
                          child: Text(method.label),
                        ),
                      )
                      .toList(),
                  onChanged: (method) => setState(
                    () => _method = method ?? FarmHarvestMethod.timbangTph,
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _pickPeriod,
                  icon: const Icon(Icons.date_range_rounded),
                  label: Text(
                    'Periode: ${_formatPeriod(_periodStartDate, _periodEndDate)}',
                  ),
                ),
                const SizedBox(height: 12),
                if (_method == FarmHarvestMethod.timbangTph) ...[
                  TextFormField(
                    controller: _tphController,
                    maxLength: 120,
                    decoration: const InputDecoration(
                      labelText: 'Nama / nomor TPH',
                      prefixIcon: Icon(Icons.location_on_outlined),
                    ),
                    validator: _validateTph,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _weightController,
                    inputFormatters: const [
                      ThousandsInputFormatter(allowDecimal: true),
                    ],
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Berat TBS',
                      suffixText: 'kg',
                      prefixIcon: Icon(Icons.scale_outlined),
                    ),
                    validator: _requiredPositiveDouble,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _bunchController,
                    inputFormatters: const [ThousandsInputFormatter()],
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Jumlah tandan',
                      suffixText: 'tandan',
                      prefixIcon: Icon(Icons.agriculture_outlined),
                    ),
                    validator: _requiredPositiveInt,
                  ),
                ] else ...[
                  TextFormField(
                    controller: _bunchController,
                    inputFormatters: const [ThousandsInputFormatter()],
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Jumlah tandan',
                      suffixText: 'tandan',
                      prefixIcon: Icon(Icons.agriculture_outlined),
                    ),
                    validator:
                        _method == FarmHarvestMethod.bagiRata ||
                            _method == FarmHarvestMethod.bagiTandan
                        ? _requiredPositiveInt
                        : _validateOptionalInt,
                  ),
                  if (_method == FarmHarvestMethod.bagiRata) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _shareController,
                      inputFormatters: const [ThousandsInputFormatter()],
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Jumlah bagian / penerima',
                        prefixIcon: Icon(Icons.groups_outlined),
                      ),
                      validator: _requiredPositiveInt,
                    ),
                  ],
                ],
                const SizedBox(height: 12),
                TextFormField(
                  controller: _notesController,
                  minLines: 2,
                  maxLines: 3,
                  maxLength: 1000,
                  decoration: const InputDecoration(
                    labelText: 'Catatan (opsional)',
                    alignLabelWithHint: true,
                  ),
                  validator: _validateNotes,
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 50,
                  child: FilledButton.icon(
                    onPressed: _save,
                    icon: const Icon(Icons.save_outlined),
                    label: Text(
                      widget.initial == null
                          ? 'Simpan periode panen'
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
}

class _HarvestMetricChip extends StatelessWidget {
  const _HarvestMetricChip({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    decoration: BoxDecoration(
      color: const Color(0xFFF7F9F6),
      borderRadius: BorderRadius.circular(13),
      border: Border.all(color: const Color(0xFFE9EEE9)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: SawitQColors.forest),
        const SizedBox(width: 6),
        Text(
          '$label · $value',
          style: const TextStyle(
            color: SawitQColors.text,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}
