import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../theme/sawitq_theme.dart';
import '../../shared/utils/supabase_error_message.dart';
import '../../shared/utils/number_format.dart';
import '../data/farm_repository.dart';
import '../models/palm_farm.dart';
import 'farm_detail_page.dart';

class FarmManagementPage extends StatelessWidget {
  const FarmManagementPage({
    required this.ownerId,
    required this.roleLabel,
    super.key,
  });

  final String ownerId;
  final String roleLabel;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kelola Kebun')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: FarmManagementContent(
              ownerId: ownerId,
              roleLabel: roleLabel,
            ),
          ),
        ),
      ),
    );
  }
}

class FarmManagementContent extends StatefulWidget {
  const FarmManagementContent({
    required this.ownerId,
    required this.roleLabel,
    super.key,
  });

  final String ownerId;
  final String roleLabel;

  @override
  State<FarmManagementContent> createState() => _FarmManagementContentState();
}

class _FarmManagementContentState extends State<FarmManagementContent> {
  late final FarmRepository _repository;
  List<PalmFarm> _farms = const [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _repository = FarmRepository(Supabase.instance.client);
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final farms = await _repository.fetchForOwner(widget.ownerId);
      if (!mounted) return;
      setState(() {
        _farms = farms;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Data kebun belum dapat dimuat. Pastikan migration kebun sudah diterapkan dan koneksi tersedia.';
      });
    }
  }

  Future<void> _addFarm() async {
    final draft = await showModalBottomSheet<_FarmDraft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const _FarmFormSheet(),
    );
    if (draft == null || !mounted) return;

    try {
      await _repository.createFarm(
        name: draft.name,
        areaHectares: draft.areaHectares,
        address: draft.address,
        soilType: draft.soilType,
        plantingYear: draft.plantingYear,
        normalCount: draft.normalCount,
        abnormalCount: draft.abnormalCount,
        sawitJantanCount: draft.sawitJantanCount,
        sisipanBatches: draft.sisipanBatches,
      );
      await _refresh();
      if (mounted) _showMessage('Data kebun berhasil disimpan.');
    } catch (error) {
      debugPrint('SawitQ create farm failed: $error');
      if (mounted) {
        final detail = error is PostgrestException
            ? 'Supabase ${error.code}: ${error.message}'
            : error.toString();
        _showMessage('Gagal menyimpan kebun: $detail');
      }
    }
  }

  Future<void> _deleteFarm(PalmFarm farm) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus data kebun?'),
        content: Text('Data ${farm.name} akan dihapus permanen.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _repository.deleteFarm(farm.id);
      await _refresh();
      if (mounted) _showMessage('Data kebun dihapus.');
    } catch (error) {
      if (mounted) {
        _showMessage(
          'Gagal menghapus kebun: ${userFacingSupabaseError(error)}',
        );
      }
    }
  }

  Future<void> _editFarm(PalmFarm farm) async {
    final draft = await showModalBottomSheet<_FarmEditDraft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _FarmEditSheet(farm: farm),
    );
    if (draft == null || !mounted) return;
    try {
      await _repository.updateFarm(
        farmId: farm.id,
        name: draft.name,
        areaHectares: draft.area,
        address: draft.address,
        soilType: draft.soilType,
        plantingYear: draft.plantingYear,
        normalCount: draft.normalCount,
        abnormalCount: draft.abnormalCount,
        sawitJantanCount: draft.maleCount,
      );
      await _refresh();
      if (mounted) _showMessage('Data kebun berhasil diperbarui.');
    } catch (error) {
      if (mounted) {
        _showMessage('Gagal mengubah kebun: ${userFacingSupabaseError(error)}');
      }
    }
  }

  Future<void> _openFarm(PalmFarm farm) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => FarmDetailPage(farm: farm)));
    if (mounted) await _refresh();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 10),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalArea = _farms.fold<double>(
      0,
      (total, farm) => total + farm.areaHectares,
    );
    final totalPalms = _farms.fold<int>(
      0,
      (total, farm) => total + farm.totalPalms,
    );

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          Text(
            'Kebun ${widget.roleLabel}',
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: SawitQColors.text,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Simpan luas, alamat, dan kondisi pokok sawit di setiap kebun.',
            style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 18),
          _FarmSummary(
            farmCount: _farms.length,
            totalArea: totalArea,
            totalPalms: totalPalms,
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 50,
            child: FilledButton.icon(
              onPressed: _addFarm,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Tambah kebun'),
            ),
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Daftar kebun',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
              ),
              if (!_isLoading && _farms.isNotEmpty)
                Text(
                  '${_farms.length} kebun',
                  style: const TextStyle(
                    color: SawitQColors.mutedText,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.all(28),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_errorMessage != null)
            _FarmLoadError(message: _errorMessage!, onRetry: _refresh)
          else if (_farms.isEmpty)
            const _EmptyFarmState()
          else
            ..._farms.map(
              (farm) => _FarmCard(
                farm: farm,
                onOpen: () => _openFarm(farm),
                onEdit: () => _editFarm(farm),
                onDelete: () => _deleteFarm(farm),
              ),
            ),
        ],
      ),
    );
  }
}

class _FarmSummary extends StatelessWidget {
  const _FarmSummary({
    required this.farmCount,
    required this.totalArea,
    required this.totalPalms,
  });

  final int farmCount;
  final double totalArea;
  final int totalPalms;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      decoration: BoxDecoration(
        color: SawitQColors.forest,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Expanded(child: _SummaryMetric('$farmCount', 'Kebun')),
          _summaryDivider(),
          Expanded(
            child: _SummaryMetric(
              '${formatThousands(totalArea, decimals: 1)} ha',
              'Luas',
            ),
          ),
          _summaryDivider(),
          Expanded(
            child: _SummaryMetric(formatThousands(totalPalms), 'Pokok sawit'),
          ),
        ],
      ),
    );
  }

  Widget _summaryDivider() => Container(
    width: 1,
    height: 32,
    color: Colors.white.withValues(alpha: .22),
  );
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric(this.value, this.label);

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        value,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 16,
          fontWeight: FontWeight.w800,
        ),
      ),
      const SizedBox(height: 4),
      Text(
        label,
        style: const TextStyle(color: Color(0xFFDCE9DF), fontSize: 10),
      ),
    ],
  );
}

class _FarmCard extends StatelessWidget {
  const _FarmCard({
    required this.farm,
    required this.onOpen,
    required this.onEdit,
    required this.onDelete,
  });

  final PalmFarm farm;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: SawitQColors.surface,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onOpen,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: SawitQColors.border),
              boxShadow: [
                BoxShadow(
                  color: SawitQColors.forest.withValues(alpha: .035),
                  blurRadius: 16,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        farm.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: SawitQColors.text,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 15,
                      color: SawitQColors.mutedText,
                    ),
                    IconButton(
                      tooltip: 'Edit kebun',
                      visualDensity: VisualDensity.compact,
                      onPressed: onEdit,
                      icon: const Icon(Icons.edit_outlined),
                      color: SawitQColors.forest,
                    ),
                    IconButton(
                      tooltip: 'Hapus kebun',
                      visualDensity: VisualDensity.compact,
                      onPressed: onDelete,
                      icon: const Icon(Icons.delete_outline_rounded),
                      color: SawitQColors.orangeDark,
                    ),
                  ],
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      size: 17,
                      color: SawitQColors.orangeDark,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        farm.address,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 11),
                Row(
                  children: [
                    _FarmMeta(
                      icon: Icons.landscape_outlined,
                      label:
                          '${formatThousands(farm.areaHectares, decimals: 2)} ha',
                    ),
                    const SizedBox(width: 14),
                    _FarmMeta(
                      icon: Icons.park_outlined,
                      label: '${formatThousands(farm.totalPalms)} pokok',
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(
                      Icons.timelapse_rounded,
                      size: 16,
                      color: SawitQColors.forest,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      farm.plantingYear == null
                          ? 'Tahun tanam perlu dilengkapi'
                          : 'Tanam ${farm.plantingYear} • umur ${farm.ageYears} tahun',
                      style: const TextStyle(
                        fontSize: 11,
                        color: SawitQColors.forest,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 13),
                  child: Divider(height: 1),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _PalmCountChip(label: 'Normal', count: farm.normalCount),
                    _PalmCountChip(
                      label: 'Abnormal',
                      count: farm.abnormalCount,
                    ),
                    _PalmCountChip(label: 'Sisipan', count: farm.sisipanCount),
                    _PalmCountChip(
                      label: 'Sawit jantan',
                      count: farm.sawitJantanCount,
                      orange: true,
                    ),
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

class _FarmMeta extends StatelessWidget {
  const _FarmMeta({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 16, color: SawitQColors.forest),
      const SizedBox(width: 5),
      Text(
        label,
        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
      ),
    ],
  );
}

class _PalmCountChip extends StatelessWidget {
  const _PalmCountChip({
    required this.label,
    required this.count,
    this.orange = false,
  });

  final String label;
  final int count;
  final bool orange;

  @override
  Widget build(BuildContext context) {
    final color = orange ? SawitQColors.orangeDark : SawitQColors.forest;
    final background = orange
        ? SawitQColors.orangeSoft
        : SawitQColors.paleGreen;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        '$label  ${formatThousands(count)}',
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _EmptyFarmState extends StatelessWidget {
  const _EmptyFarmState();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 30),
    decoration: BoxDecoration(
      color: SawitQColors.surface,
      border: Border.all(color: SawitQColors.border),
      borderRadius: BorderRadius.circular(20),
    ),
    child: const Column(
      children: [
        Icon(Icons.forest_outlined, size: 36, color: SawitQColors.leaf),
        SizedBox(height: 10),
        Text(
          'Belum ada data kebun',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
        ),
        SizedBox(height: 4),
        Text(
          'Tambahkan kebun pertama untuk mulai mencatat luas dan jumlah pokok sawit.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: SawitQColors.mutedText,
            fontSize: 11,
            height: 1.5,
          ),
        ),
      ],
    ),
  );
}

class _FarmLoadError extends StatelessWidget {
  const _FarmLoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: SawitQColors.orangeSoft,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          message,
          style: const TextStyle(
            color: SawitQColors.orangeDark,
            fontSize: 12,
            height: 1.5,
          ),
        ),
        TextButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Coba lagi'),
        ),
      ],
    ),
  );
}

class _FarmDraft {
  const _FarmDraft({
    required this.name,
    required this.areaHectares,
    required this.address,
    required this.soilType,
    required this.plantingYear,
    required this.normalCount,
    required this.abnormalCount,
    required this.sawitJantanCount,
    required this.sisipanBatches,
  });

  final String name;
  final double areaHectares;
  final String address;
  final String soilType;
  final int plantingYear;
  final int normalCount;
  final int abnormalCount;
  final int sawitJantanCount;
  final List<Map<String, int>> sisipanBatches;
}

class _FarmFormSheet extends StatefulWidget {
  const _FarmFormSheet();

  @override
  State<_FarmFormSheet> createState() => _FarmFormSheetState();
}

class _FarmFormSheetState extends State<_FarmFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _areaController = TextEditingController();
  final _addressController = TextEditingController();
  String _soilType = 'mineral';
  final _plantingYearController = TextEditingController(
    text: DateTime.now().year.toString(),
  );
  final _normalController = TextEditingController(text: '0');
  final _abnormalController = TextEditingController(text: '0');
  final _maleController = TextEditingController(text: '0');
  final List<_SisipanBatchDraftControllers> _sisipanBatches = [];

  @override
  void dispose() {
    _nameController.dispose();
    _areaController.dispose();
    _addressController.dispose();
    _plantingYearController.dispose();
    _normalController.dispose();
    _abnormalController.dispose();
    _maleController.dispose();
    for (final batch in _sisipanBatches) {
      batch.dispose();
    }
    super.dispose();
  }

  void _addSisipanBatch() {
    setState(() => _sisipanBatches.add(_SisipanBatchDraftControllers()));
  }

  void _removeSisipanBatch(int index) {
    setState(() {
      _sisipanBatches.removeAt(index).dispose();
    });
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    for (final batch in _sisipanBatches) {
      if (!(batch.formKey.currentState?.validate() ?? false)) return;
    }
    Navigator.pop(
      context,
      _FarmDraft(
        name: _nameController.text.trim(),
        areaHectares: parseGroupedNumber(_areaController.text)!,
        address: _addressController.text.trim(),
        soilType: _soilType,
        plantingYear: int.parse(_plantingYearController.text.trim()),
        normalCount: parseGroupedInt(_normalController.text)!,
        abnormalCount: parseGroupedInt(_abnormalController.text)!,
        sawitJantanCount: parseGroupedInt(_maleController.text)!,
        sisipanBatches: _sisipanBatches
            .map(
              (batch) => {
                'planted_year': int.parse(batch.year.text.trim()),
                'count': parseGroupedInt(batch.count.text)!,
              },
            )
            .toList(),
      ),
    );
  }

  String? _validateRequired(String? value) =>
      value == null || value.trim().isEmpty ? 'Bagian ini wajib diisi.' : null;

  String? _validateFarmName(String? value) {
    final required = _validateRequired(value);
    if (required != null) return required;
    if (value!.trim().length > 120) return 'Nama kebun maksimal 120 karakter.';
    return null;
  }

  String? _validateAddress(String? value) {
    final required = _validateRequired(value);
    if (required != null) return required;
    if (value!.trim().length > 500) return 'Alamat maksimal 500 karakter.';
    return null;
  }

  String? _validateArea(String? value) {
    if (value == null || value.trim().isEmpty) return 'Luas kebun wajib diisi.';
    final area = parseGroupedNumber(value);
    if (area == null || area <= 0 || area > 9999999999.99) {
      return 'Luas harus lebih dari 0 dan maksimal 9.999.999.999,99 hektare.';
    }
    return null;
  }

  String? _validateCount(String? value) {
    final count = parseGroupedInt(value ?? '');
    if (count == null || count < 0 || count > 2147483647) {
      return 'Masukkan jumlah 0–2.147.483.647.';
    }
    return null;
  }

  String? _validateSisipanCount(String? value) {
    final count = parseGroupedInt(value ?? '');
    if (count == null || count <= 0 || count > 2147483647) {
      return 'Jumlah sisipan harus lebih dari 0.';
    }
    return null;
  }

  String? _validatePlantingYear(String? value) {
    final year = int.tryParse(value?.trim() ?? '');
    if (year == null || year < 1900 || year > DateTime.now().year) {
      return 'Masukkan tahun 1900–${DateTime.now().year}.';
    }
    return null;
  }

  String? _validateSisipanYear(String? value) {
    final year = int.tryParse(value?.trim() ?? '');
    final firstYear = int.tryParse(_plantingYearController.text.trim());
    if (year == null ||
        firstYear == null ||
        year < firstYear ||
        year > DateTime.now().year) {
      return 'Tahun sisipan harus antara tahun tanam pertama dan tahun ini.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * .9;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        constraints: BoxConstraints(maxHeight: maxHeight),
        decoration: const BoxDecoration(
          color: SawitQColors.canvas,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: SawitQColors.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Tambah data kebun',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const Text(
                  'Isi identitas kebun dan jumlah pokok berdasarkan kategori.',
                  style: TextStyle(color: SawitQColors.mutedText, fontSize: 12),
                ),
                const SizedBox(height: 18),
                TextFormField(
                  controller: _nameController,
                  maxLength: 120,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Nama kebun',
                    prefixIcon: Icon(Icons.park_outlined),
                  ),
                  validator: _validateFarmName,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _areaController,
                  inputFormatters: const [
                    ThousandsInputFormatter(allowDecimal: true),
                  ],
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Luas kebun',
                    hintText: 'Contoh: 4,5',
                    suffixText: 'hektare',
                    prefixIcon: Icon(Icons.landscape_outlined),
                  ),
                  validator: _validateArea,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _addressController,
                  maxLength: 500,
                  textCapitalization: TextCapitalization.sentences,
                  minLines: 2,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Alamat kebun',
                    alignLabelWithHint: true,
                    prefixIcon: Icon(Icons.location_on_outlined),
                  ),
                  validator: _validateAddress,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _soilType,
                  decoration: const InputDecoration(
                    labelText: 'Jenis tanah kebun',
                    prefixIcon: Icon(Icons.terrain_outlined),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'mineral',
                      child: Text('Tanah mineral'),
                    ),
                    DropdownMenuItem(
                      value: 'peat',
                      child: Text('Tanah gambut'),
                    ),
                  ],
                  onChanged: (value) =>
                      setState(() => _soilType = value ?? 'mineral'),
                ),
                const SizedBox(height: 18),
                TextFormField(
                  controller: _plantingYearController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Tahun tanam pertama',
                    hintText: 'Contoh: 2018',
                    prefixIcon: Icon(Icons.calendar_month_outlined),
                  ),
                  validator: _validatePlantingYear,
                  onChanged: (_) {
                    for (final batch in _sisipanBatches) {
                      batch.formKey.currentState?.validate();
                    }
                  },
                ),
                const SizedBox(height: 18),
                const Text(
                  'Jumlah pokok sawit',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 2,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 2.8,
                  children: [
                    _countInput('Normal', _normalController),
                    _countInput('Abnormal', _abnormalController),
                    _countInput('Sawit jantan', _maleController),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Sisipan per tahun tanam',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _addSisipanBatch,
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Tambah batch'),
                    ),
                  ],
                ),
                if (_sisipanBatches.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 6),
                    child: Text(
                      'Jika kebun memiliki sisipan, tambahkan jumlah dan tahun tanam untuk setiap batch.',
                      style: TextStyle(
                        color: SawitQColors.mutedText,
                        fontSize: 11,
                        height: 1.45,
                      ),
                    ),
                  ),
                ..._sisipanBatches.asMap().entries.map((entry) {
                  final index = entry.key;
                  final batch = entry.value;
                  return Form(
                    key: batch.formKey,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: SawitQColors.paleGreen,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Batch sisipan ${index + 1}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Hapus batch',
                                onPressed: () => _removeSisipanBatch(index),
                                icon: const Icon(Icons.close_rounded),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: batch.year,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Tahun tanam',
                                  ),
                                  validator: _validateSisipanYear,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextFormField(
                                  controller: batch.count,
                                  inputFormatters: const [
                                    ThousandsInputFormatter(),
                                  ],
                                  keyboardType: TextInputType.number,
                                  maxLength: 10,
                                  decoration: const InputDecoration(
                                    labelText: 'Jumlah pokok',
                                  ),
                                  validator: _validateSisipanCount,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 18),
                SizedBox(
                  height: 50,
                  child: FilledButton.icon(
                    onPressed: _save,
                    icon: const Icon(Icons.save_outlined),
                    label: const Text('Simpan kebun'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _countInput(String label, TextEditingController controller) =>
      TextFormField(
        controller: controller,
        inputFormatters: const [ThousandsInputFormatter()],
        keyboardType: TextInputType.number,
        decoration: InputDecoration(
          labelText: label,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 11,
          ),
        ),
        validator: _validateCount,
      );
}

class _SisipanBatchDraftControllers {
  final formKey = GlobalKey<FormState>();
  final year = TextEditingController(text: DateTime.now().year.toString());
  final count = TextEditingController(text: '0');

  void dispose() {
    year.dispose();
    count.dispose();
  }
}

class _FarmEditDraft {
  const _FarmEditDraft({
    required this.name,
    required this.area,
    required this.address,
    required this.soilType,
    required this.plantingYear,
    required this.normalCount,
    required this.abnormalCount,
    required this.maleCount,
  });

  final String name;
  final double area;
  final String address;
  final String soilType;
  final int plantingYear;
  final int normalCount;
  final int abnormalCount;
  final int maleCount;
}

class _FarmEditSheet extends StatefulWidget {
  const _FarmEditSheet({required this.farm});

  final PalmFarm farm;

  @override
  State<_FarmEditSheet> createState() => _FarmEditSheetState();
}

class _FarmEditSheetState extends State<_FarmEditSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _area;
  late final TextEditingController _address;
  late String _soilType;
  late final TextEditingController _year;
  late final TextEditingController _normal;
  late final TextEditingController _abnormal;
  late final TextEditingController _male;

  @override
  void initState() {
    super.initState();
    final farm = widget.farm;
    _name = TextEditingController(text: farm.name);
    _area = TextEditingController(
      text: formatThousands(farm.areaHectares, decimals: 2),
    );
    _address = TextEditingController(text: farm.address);
    _soilType = farm.soilType;
    _year = TextEditingController(text: farm.plantingYear?.toString() ?? '');
    _normal = TextEditingController(text: formatThousands(farm.normalCount));
    _abnormal = TextEditingController(
      text: formatThousands(farm.abnormalCount),
    );
    _male = TextEditingController(text: formatThousands(farm.sawitJantanCount));
  }

  @override
  void dispose() {
    _name.dispose();
    _area.dispose();
    _address.dispose();
    _year.dispose();
    _normal.dispose();
    _abnormal.dispose();
    _male.dispose();
    super.dispose();
  }

  String? _countError(String? value) {
    final count = parseGroupedInt(value ?? '');
    return count == null || count < 0 || count > 2147483647
        ? 'Jumlah harus 0–2.147.483.647.'
        : null;
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      _FarmEditDraft(
        name: _name.text.trim(),
        area: parseGroupedNumber(_area.text)!,
        address: _address.text.trim(),
        soilType: _soilType,
        plantingYear: int.parse(_year.text.trim()),
        normalCount: parseGroupedInt(_normal.text)!,
        abnormalCount: parseGroupedInt(_abnormal.text)!,
        maleCount: parseGroupedInt(_male.text)!,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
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
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 26),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Edit data kebun',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _name,
                maxLength: 120,
                decoration: const InputDecoration(labelText: 'Nama kebun'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Nama kebun wajib diisi.'
                    : null,
              ),
              TextFormField(
                controller: _area,
                inputFormatters: const [
                  ThousandsInputFormatter(allowDecimal: true),
                ],
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Luas kebun',
                  suffixText: 'ha',
                ),
                validator: (value) {
                  final number = parseGroupedNumber(value ?? '');
                  return number == null || number <= 0 || number > 9999999999.99
                      ? 'Masukkan luas lebih dari 0.'
                      : null;
                },
              ),
              TextFormField(
                controller: _address,
                maxLength: 500,
                minLines: 2,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Alamat kebun'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Alamat wajib diisi.'
                    : null,
              ),
              DropdownButtonFormField<String>(
                initialValue: _soilType,
                decoration: const InputDecoration(labelText: 'Jenis tanah'),
                items: const [
                  DropdownMenuItem(
                    value: 'mineral',
                    child: Text('Tanah mineral'),
                  ),
                  DropdownMenuItem(value: 'peat', child: Text('Tanah gambut')),
                ],
                onChanged: (value) =>
                    setState(() => _soilType = value ?? 'mineral'),
              ),
              TextFormField(
                controller: _year,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Tahun tanam pertama',
                ),
                validator: (value) {
                  final year = int.tryParse(value ?? '');
                  return year == null ||
                          year < 1900 ||
                          year > DateTime.now().year
                      ? 'Tahun tanam tidak valid.'
                      : null;
                },
              ),
              const SizedBox(height: 8),
              for (final entry in <(String, TextEditingController)>[
                ('Pokok normal', _normal),
                ('Pokok abnormal', _abnormal),
                ('Sawit jantan', _male),
              ])
                TextFormField(
                  controller: entry.$2,
                  inputFormatters: const [ThousandsInputFormatter()],
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: entry.$1),
                  validator: _countError,
                ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _save,
                icon: const Icon(Icons.save_outlined),
                label: const Text('Simpan perubahan'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
