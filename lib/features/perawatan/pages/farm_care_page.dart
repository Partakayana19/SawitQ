import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../features/farms/models/palm_farm.dart';
import '../../farms/data/farm_repository.dart';
import '../../farms/pages/farm_management_page.dart';
import '../../fertilizer/pages/fertilizer_calculator_page.dart';
import '../../fertilizer/pages/fertilizer_guide_page.dart';
import '../../fertilizer/data/fertilizer_guide_repository.dart';
import '../../fertilizer/models/fertilizer_guide.dart';
import '../../shared/utils/supabase_error_message.dart';
import '../../shared/utils/number_format.dart';
import '../../../theme/sawitq_theme.dart';
import '../../weather/pages/bmkg_farm_weather_sheet.dart';
import '../data/farm_care_repository.dart';
import '../models/farm_care_activity.dart';

class FarmCarePage extends StatefulWidget {
  const FarmCarePage({required this.farm, super.key});

  final PalmFarm farm;

  @override
  State<FarmCarePage> createState() => _FarmCarePageState();
}

class _FarmCarePageState extends State<FarmCarePage> {
  late final FarmCareRepository _repository;
  late PalmFarm _farm;
  List<FarmCareActivity> _activities = const [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _farm = widget.farm;
    _repository = FarmCareRepository(Supabase.instance.client);
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final records = await _repository.fetchForFarm(_farm.id);
      if (!mounted) return;
      setState(() {
        _activities = records;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage =
            'Data perawatan belum dapat dimuat. Terapkan migration terbaru.';
      });
    }
  }

  Future<void> _addActivity() async {
    final draft = await showModalBottomSheet<_CareDraft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _CareFormSheet(farm: _farm),
    );
    if (draft == null || !mounted) return;
    try {
      await _repository.create(
        farmId: _farm.id,
        type: draft.type,
        date: draft.date,
        productName: draft.productName,
        customActivityName: draft.customActivityName,
        quantity: draft.quantity,
        dosePerPalm: draft.dosePerPalm,
        unit: draft.unit,
        cost: draft.cost,
        notes: draft.notes,
      );
      await _load();
      if (mounted) _message('Pelaksanaan perawatan berhasil dicatat.');
    } catch (error) {
      if (mounted) {
        _message(
          'Gagal menyimpan perawatan: ${userFacingSupabaseError(error)}',
        );
      }
    }
  }

  Future<void> _editActivity(FarmCareActivity activity) async {
    final draft = await showModalBottomSheet<_CareDraft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _CareFormSheet(farm: _farm, initial: activity),
    );
    if (draft == null || !mounted) return;
    try {
      await _repository.update(
        activityId: activity.id,
        type: draft.type,
        clearCustomActivityName: activity.customActivityName != null,
        date: draft.date,
        productName: draft.productName,
        customActivityName: draft.customActivityName,
        isCompleted: activity.status == 'selesai',
        quantity: draft.quantity,
        dosePerPalm: draft.dosePerPalm,
        includeDosePerPalm:
            draft.dosePerPalm != null || activity.dosePerPalm != null,
        unit: draft.unit,
        cost: draft.cost,
        notes: draft.notes,
      );
      await _load();
      if (mounted) _message('Perawatan berhasil diperbarui.');
    } catch (error) {
      if (mounted) {
        _message('Gagal mengubah perawatan: ${userFacingSupabaseError(error)}');
      }
    }
  }

  Future<void> _deleteActivity(FarmCareActivity activity) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus catatan perawatan?'),
        content: const Text('Data yang dihapus tidak dapat dikembalikan.'),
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
      await _repository.delete(activity.id);
      await _load();
      if (mounted) _message('Catatan perawatan dihapus.');
    } catch (error) {
      if (mounted) {
        _message(
          'Gagal menghapus perawatan: ${userFacingSupabaseError(error)}',
        );
      }
    }
  }

  Future<void> _complete(FarmCareActivity activity) async {
    final result = await showDialog<_CareCompletionDraft>(
      context: context,
      builder: (context) => const _CareCompletionDialog(),
    );
    if (result == null || !mounted) return;
    try {
      await _repository.markComplete(
        activityId: activity.id,
        completedAt: DateTime.now(),
        actualQuantity: result.actualQuantity,
        actualCost: result.actualCost,
        completionNotes: result.notes,
      );
      await _load();
      if (mounted) _message('Tugas selesai dan hasil aktual tersimpan.');
    } catch (error) {
      if (mounted) {
        _message(
          'Status belum dapat diperbarui: ${userFacingSupabaseError(error)}',
        );
      }
    }
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _openFertilizerGuide() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => FertilizerGuidePage(farm: _farm)),
    );
  }

  Future<void> _openFertilizerCalculator() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => FertilizerCalculatorPage(farm: _farm),
      ),
    );
  }

  Future<void> _openWeatherForecast() async {
    if (_farm.bmkgAdm4Code == null) {
      final openManagement = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Lokasi BMKG belum diatur'),
          content: const Text(
            'Atur kode wilayah ADM4 pada data kebun agar prakiraan cuaca sesuai lokasi.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Nanti'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Kelola kebun'),
            ),
          ],
        ),
      );
      if (openManagement != true || !mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) =>
              FarmManagementPage(ownerId: _farm.ownerId, roleLabel: 'Petani'),
        ),
      );
      if (!mounted) return;
      try {
        final farms = await FarmRepository(
          Supabase.instance.client,
        ).fetchForOwner(_farm.ownerId);
        final refreshedFarm = farms.where((farm) => farm.id == _farm.id);
        if (refreshedFarm.isNotEmpty) {
          setState(() => _farm = refreshedFarm.first);
        }
      } catch (error) {
        debugPrint('Refresh farm weather location failed: $error');
      }
    }
    if (_farm.bmkgAdm4Code == null || !mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BmkgFarmWeatherSheet(farm: _farm),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Perawatan Kebun')),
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
                  _FarmCareHeader(farm: _farm),
                  const SizedBox(height: 12),
                  _WeatherForecastCard(
                    hasLocation: _farm.bmkgAdm4Code != null,
                    onTap: _openWeatherForecast,
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'PANDUAN & DOSIS PUPUK',
                    style: TextStyle(
                      color: SawitQColors.mutedText,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: .7,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _FertilizerToolCard(
                    icon: Icons.menu_book_rounded,
                    title: 'Panduan pupuk',
                    subtitle: _farm.soilType == 'peat'
                        ? 'Rekomendasi untuk tanah gambut'
                        : 'Rekomendasi untuk tanah mineral',
                    background: SawitQColors.paleGreen,
                    iconColors: const [SawitQColors.forest, SawitQColors.leaf],
                    onTap: _openFertilizerGuide,
                  ),
                  const SizedBox(height: 10),
                  _FertilizerToolCard(
                    icon: Icons.calculate_rounded,
                    title: 'Kalkulator dosis per kebun',
                    subtitle:
                        '${formatThousands(_farm.normalCount + _farm.sisipanCount)} pokok normal + sisipan',
                    background: SawitQColors.orangeSoft,
                    iconColors: const [
                      SawitQColors.orangeDark,
                      SawitQColors.orange,
                    ],
                    onTap: _openFertilizerCalculator,
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 50,
                    child: FilledButton.icon(
                      onPressed: _addActivity,
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Tambah perawatan'),
                    ),
                  ),
                  const SizedBox(height: 23),
                  const Text(
                    'Jadwal & riwayat',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  if (_isLoading)
                    const Padding(
                      padding: EdgeInsets.all(28),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_errorMessage != null)
                    _CareError(message: _errorMessage!, onRetry: _load)
                  else if (_activities.isEmpty)
                    const _EmptyCare()
                  else
                    ..._activities.map(
                      (activity) => _CareActivityCard(
                        activity: activity,
                        onComplete: () => _complete(activity),
                        onEdit: () => _editActivity(activity),
                        onDelete: () => _deleteActivity(activity),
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

class _FertilizerToolCard extends StatelessWidget {
  const _FertilizerToolCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.background,
    required this.iconColors,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final Color background;
  final List<Color> iconColors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: background,
    borderRadius: BorderRadius.circular(18),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: iconColors,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: iconColors.first.withValues(alpha: .22),
                    blurRadius: 9,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Icon(icon, color: Colors.white, size: 22),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: SawitQColors.text,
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
            const SizedBox(width: 8),
            const Icon(
              Icons.chevron_right_rounded,
              color: SawitQColors.mutedText,
              size: 22,
            ),
          ],
        ),
      ),
    ),
  );
}

class _WeatherForecastCard extends StatelessWidget {
  const _WeatherForecastCard({required this.hasLocation, required this.onTap});

  final bool hasLocation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: SawitQColors.orangeSoft,
    borderRadius: BorderRadius.circular(18),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Row(
          children: [
            Icon(
              Icons.wb_cloudy_outlined,
              color: SawitQColors.orangeDark,
              size: 23,
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Prakiraan cuaca kebun',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: SawitQColors.orangeDark,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    hasLocation
                        ? 'BMKG 3 hari dan saran aktivitas kebun.'
                        : 'Atur lokasi BMKG agar prakiraan sesuai kebun.',
                    style: TextStyle(
                      fontSize: 11,
                      color: SawitQColors.orangeDark,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: SawitQColors.orangeDark),
          ],
        ),
      ),
    ),
  );
}

class _FarmCareHeader extends StatelessWidget {
  const _FarmCareHeader({required this.farm});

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
          backgroundColor: SawitQColors.forest,
          child: Icon(Icons.spa_outlined, color: Colors.white),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                farm.name,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                farm.plantingYear == null
                    ? 'Tahun tanam belum dilengkapi'
                    : 'Tanam ${farm.plantingYear} • umur ${farm.ageYears} tahun',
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
  );
}

class _CareActivityCard extends StatelessWidget {
  const _CareActivityCard({
    required this.activity,
    required this.onComplete,
    required this.onEdit,
    required this.onDelete,
  });

  final FarmCareActivity activity;
  final VoidCallback onComplete;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final isDone = activity.status == 'selesai';
    final date = activity.date;
    final detail = [
      if (activity.productName?.isNotEmpty ?? false) activity.productName,
      if (!isDone && activity.quantity != null)
        '${formatThousands(activity.quantity!, decimals: activity.quantity! % 1 == 0 ? 0 : 1)} ${activity.unit ?? ''}'
            .trim(),
      if (activity.dosePerPalm != null)
        '${formatThousands(activity.dosePerPalm!, decimals: 3)} ${activity.unit ?? ''}/pokok'
            .trim(),
      if ((activity.notes ?? '').isNotEmpty) activity.notes,
    ].join(' • ');
    return Container(
      margin: const EdgeInsets.only(bottom: 11),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: SawitQColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            backgroundColor: isDone
                ? SawitQColors.paleGreen
                : SawitQColors.orangeSoft,
            child: Icon(
              _iconFor(activity.type),
              color: isDone ? SawitQColors.forest : SawitQColors.orangeDark,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        activity.customActivityName ?? activity.type.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: SawitQColors.text,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _CareActionButton(
                      tooltip: 'Edit perawatan',
                      icon: Icons.edit_outlined,
                      foreground: SawitQColors.forest,
                      background: SawitQColors.paleGreen,
                      onPressed: onEdit,
                    ),
                    const SizedBox(width: 6),
                    _CareActionButton(
                      tooltip: 'Hapus perawatan',
                      icon: Icons.delete_outline_rounded,
                      foreground: const Color(0xFFB3261E),
                      background: const Color(0xFFFFEEEE),
                      onPressed: onDelete,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year} • ${isDone ? 'Sudah dilaksanakan' : 'Direncanakan'}',
                  style: const TextStyle(
                    color: SawitQColors.mutedText,
                    fontSize: 11,
                  ),
                ),
                if (isDone &&
                    (activity.actualQuantity != null ||
                        activity.actualCost != null ||
                        (activity.completionNotes?.isNotEmpty ?? false))) ...[
                  const SizedBox(height: 8),
                  _ExecutionSummary(activity: activity),
                ],
                if (detail.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    detail,
                    style: const TextStyle(fontSize: 11, height: 1.4),
                  ),
                ],
                if (!isDone && activity.cost > 0) ...[
                  const SizedBox(height: 5),
                  Text(
                    'Biaya Rp ${formatThousands(activity.cost)}',
                    style: const TextStyle(
                      color: SawitQColors.forest,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                if (!isDone)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: onComplete,
                      icon: const Icon(Icons.check_circle_outline, size: 17),
                      label: const Text('Tandai selesai'),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  IconData _iconFor(FarmCareType type) => switch (type) {
    FarmCareType.pemupukan => Icons.grass,
    FarmCareType.penyemprotan => Icons.water_drop_outlined,
    FarmCareType.kastrasi => Icons.content_cut_outlined,
    FarmCareType.sanitasi => Icons.cleaning_services_outlined,
    FarmCareType.pruning => Icons.content_cut_outlined,
    FarmCareType.lainnya => Icons.build_outlined,
  };
}

class _CareActionButton extends StatelessWidget {
  const _CareActionButton({
    required this.tooltip,
    required this.icon,
    required this.foreground,
    required this.background,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final Color foreground;
  final Color background;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: onPressed,
    visualDensity: VisualDensity.compact,
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints.tightFor(width: 34, height: 34),
    style: IconButton.styleFrom(
      foregroundColor: foreground,
      backgroundColor: background,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
    ),
    icon: Icon(icon, size: 17),
  );
}

class _ExecutionSummary extends StatelessWidget {
  const _ExecutionSummary({required this.activity});

  final FarmCareActivity activity;

  @override
  Widget build(BuildContext context) {
    final actualQuantity = activity.actualQuantity == null
        ? null
        : '${formatThousands(activity.actualQuantity!, decimals: activity.actualQuantity! % 1 == 0 ? 0 : 1)} ${activity.unit ?? ''}'
              .trim();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: SawitQColors.paleGreen,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Rincian pelaksanaan',
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          if (actualQuantity != null)
            Text(
              'Jumlah terlaksana: $actualQuantity',
              style: const TextStyle(fontSize: 10),
            ),
          if (activity.actualCost != null)
            Text(
              'Biaya pelaksanaan: Rp ${formatThousands(activity.actualCost!)}',
              style: const TextStyle(fontSize: 10),
            ),
          if ((activity.completionNotes ?? '').isNotEmpty)
            Text(
              'Hasil: ${activity.completionNotes}',
              style: const TextStyle(fontSize: 10),
            ),
        ],
      ),
    );
  }
}

class _EmptyCare extends StatelessWidget {
  const _EmptyCare();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(28),
    child: Column(
      children: [
        Icon(
          Icons.event_available_outlined,
          size: 36,
          color: SawitQColors.leaf,
        ),
        SizedBox(height: 10),
        Text('Belum ada catatan perawatan'),
      ],
    ),
  );
}

class _CareError extends StatelessWidget {
  const _CareError({required this.message, required this.onRetry});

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

class _CareDraft {
  const _CareDraft({
    required this.type,
    required this.date,
    required this.productName,
    required this.customActivityName,
    required this.quantity,
    required this.dosePerPalm,
    required this.unit,
    required this.cost,
    required this.notes,
  });

  final FarmCareType type;
  final DateTime date;
  final String? productName;
  final String? customActivityName;
  final double? quantity;
  final double? dosePerPalm;
  final String? unit;
  final double cost;
  final String? notes;
}

class _CareCompletionDraft {
  const _CareCompletionDraft({
    required this.actualQuantity,
    required this.actualCost,
    required this.notes,
  });

  final double? actualQuantity;
  final double? actualCost;
  final String? notes;
}

class _FertilizerTaskOption {
  const _FertilizerTaskOption({
    required this.code,
    required this.name,
    required this.semester1Kg,
    required this.semester2Kg,
  });

  final String code;
  final String name;
  final double semester1Kg;
  final double semester2Kg;

  double amountForSemester(int semester) =>
      semester == 1 ? semester1Kg : semester2Kg;
}

class _FertilizerTaskGuide {
  const _FertilizerTaskGuide({
    required this.options,
    required this.includedPalmCount,
    required this.excludedPalmCount,
  });

  final List<_FertilizerTaskOption> options;
  final int includedPalmCount;
  final int excludedPalmCount;
}

class _CareCompletionDialog extends StatefulWidget {
  const _CareCompletionDialog();

  @override
  State<_CareCompletionDialog> createState() => _CareCompletionDialogState();
}

class _CareCompletionDialogState extends State<_CareCompletionDialog> {
  final _formKey = GlobalKey<FormState>();
  final _quantityController = TextEditingController();
  final _costController = TextEditingController();
  final _notesController = TextEditingController();

  @override
  void dispose() {
    _quantityController.dispose();
    _costController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  String? _validateOptionalNumber(String? value, {required bool allowZero}) {
    if (value == null || value.trim().isEmpty) return null;
    final number = parseGroupedNumber(value);
    final maximum = allowZero ? 99999999999.99 : 9999999999.99;
    if (number == null ||
        (allowZero ? number < 0 : number <= 0) ||
        number > maximum) {
      return allowZero ? 'Masukkan angka 0 atau lebih.' : 'Harus lebih dari 0.';
    }
    return null;
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      _CareCompletionDraft(
        actualQuantity: _quantityController.text.trim().isEmpty
            ? null
            : parseGroupedNumber(_quantityController.text),
        actualCost: _costController.text.trim().isEmpty
            ? null
            : parseGroupedNumber(_costController.text),
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Konfirmasi tugas selesai'),
    content: Form(
      key: _formKey,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Masukkan hasil pekerjaan yang sudah dilakukan.',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _quantityController,
              inputFormatters: const [
                ThousandsInputFormatter(allowDecimal: true),
              ],
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Jumlah aktual (opsional)',
                prefixIcon: Icon(Icons.scale_outlined),
              ),
              validator: (value) =>
                  _validateOptionalNumber(value, allowZero: false),
            ),
            TextFormField(
              controller: _costController,
              inputFormatters: const [
                ThousandsInputFormatter(allowDecimal: true),
              ],
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Biaya aktual (opsional)',
                prefixIcon: Icon(Icons.payments_outlined),
                prefixText: 'Rp ',
              ),
              validator: (value) =>
                  _validateOptionalNumber(value, allowZero: true),
            ),
            TextFormField(
              controller: _notesController,
              maxLength: 1000,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Catatan hasil kerja (opsional)',
                prefixIcon: Icon(Icons.notes_rounded),
              ),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton.icon(
        onPressed: _save,
        icon: const Icon(Icons.check_circle_outline),
        label: const Text('Konfirmasi selesai'),
      ),
    ],
  );
}

class _CareFormSheet extends StatefulWidget {
  const _CareFormSheet({required this.farm, this.initial});

  final PalmFarm farm;
  final FarmCareActivity? initial;

  @override
  State<_CareFormSheet> createState() => _CareFormSheetState();
}

class _CareFormSheetState extends State<_CareFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _productController;
  late final TextEditingController _customActivityController;
  late final TextEditingController _quantityController;
  late final TextEditingController _dosePerPalmController;
  late final TextEditingController _unitController;
  late final TextEditingController _costController;
  late final TextEditingController _notesController;
  late FarmCareType _type;
  late DateTime _date;
  _FertilizerTaskGuide? _fertilizerGuide;
  bool _isLoadingFertilizerGuide = true;
  String? _fertilizerGuideError;
  String? _selectedFertilizerCode;
  int _selectedSemester = 1;
  bool _isManualDose = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _productController = TextEditingController(
      text: initial?.productName ?? '',
    );
    _customActivityController = TextEditingController(
      text: initial?.customActivityName ?? '',
    );
    _quantityController = TextEditingController(
      text: initial?.quantity == null
          ? ''
          : formatThousands(initial!.quantity!, decimals: 2),
    );
    _dosePerPalmController = TextEditingController(
      text: initial?.dosePerPalm == null
          ? ''
          : formatThousands(initial!.dosePerPalm!, decimals: 4),
    );
    _unitController = TextEditingController(text: initial?.unit ?? '');
    _costController = TextEditingController(
      text: formatThousands(initial?.cost ?? 0),
    );
    _notesController = TextEditingController(text: initial?.notes ?? '');
    _type = initial?.type ?? FarmCareType.pemupukan;
    _date = initial?.date ?? DateTime.now();
    _isManualDose = initial?.dosePerPalm != null;
    if (initial?.productName?.endsWith('Semester 2') ?? false) {
      _selectedSemester = 2;
    }
    _loadFertilizerGuide();
  }

  Future<void> _loadFertilizerGuide() async {
    try {
      final repository = FertilizerGuideRepository(Supabase.instance.client);
      final farmRepository = FarmRepository(Supabase.instance.client);
      final results = await Future.wait([
        repository.fetchGuide(widget.farm.soilType),
        farmRepository.fetchSisipanBatches(widget.farm.id),
      ]);
      final guide = results[0] as FertilizerGuideData;
      final batches = results[1] as List<FarmSisipanBatch>;
      final currentYear = DateTime.now().year;
      final estimate = FertilizerDoseCalculator.calculateForFarm(
        farm: widget.farm,
        sisipanBatches: batches,
        normalPalmCount: widget.farm.normalCount,
        plantingYear: widget.farm.plantingYear,
        calculationYear: currentYear,
        ageBands: guide.ageBands,
        rates: guide.rates,
      );
      final calculation = estimate.dose;
      final namesByCode = <String, String>{};
      final semester1ByCode = <String, double>{};
      final semester2ByCode = <String, double>{};
      for (final rate in guide.rates) {
        namesByCode.putIfAbsent(rate.fertilizerCode, () => rate.fertilizerName);
        semester1ByCode.putIfAbsent(rate.fertilizerCode, () => 0);
        semester2ByCode.putIfAbsent(rate.fertilizerCode, () => 0);
      }
      for (final group in calculation.groups) {
        for (final line in group.lines) {
          semester1ByCode.update(
            line.rate.fertilizerCode,
            (total) => total + line.semester1TotalKg,
          );
          semester2ByCode.update(
            line.rate.fertilizerCode,
            (total) => total + line.semester2TotalKg,
          );
        }
      }
      final options = namesByCode.entries
          .map(
            (entry) => _FertilizerTaskOption(
              code: entry.key,
              name: entry.value,
              semester1Kg: semester1ByCode[entry.key] ?? 0,
              semester2Kg: semester2ByCode[entry.key] ?? 0,
            ),
          )
          .toList();
      if (!mounted) return;
      setState(() {
        _fertilizerGuide = _FertilizerTaskGuide(
          options: options,
          includedPalmCount: calculation.includedPalmCount,
          excludedPalmCount: estimate.totalExcludedCount,
        );
        _isLoadingFertilizerGuide = false;
        _fertilizerGuideError = null;
        final initialProduct = widget.initial?.productName
            ?.split(' · Semester')
            .first;
        for (final option in options) {
          if (initialProduct == option.name) {
            _selectedFertilizerCode = option.code;
            break;
          }
        }
        _selectedFertilizerCode ??= options.isEmpty ? null : options.first.code;
        if (options.isEmpty) {
          _isManualDose = true;
          _syncManualDoseTotal();
        }
        _syncFertilizerQuantity();
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoadingFertilizerGuide = false;
        _fertilizerGuideError = userFacingSupabaseError(error);
        _isManualDose = true;
        _syncManualDoseTotal();
      });
    }
  }

  void _syncFertilizerQuantity() {
    final options =
        _fertilizerGuide?.options ?? const <_FertilizerTaskOption>[];
    for (final option in options) {
      if (option.code == _selectedFertilizerCode) {
        final amount = option.amountForSemester(_selectedSemester);
        if (_isManualDose || amount <= 0) {
          _isManualDose = true;
          _syncManualDoseTotal();
          return;
        }
        _quantityController.text = amount > 0
            ? formatThousands(amount, decimals: 2)
            : '';
        _unitController.text = 'kg';
        return;
      }
    }
  }

  int get _manualPalmCount => widget.farm.totalPalms;

  void _syncManualDoseTotal() {
    final dose = parseGroupedNumber(_dosePerPalmController.text);
    final total = dose == null ? null : dose * _manualPalmCount;
    _quantityController.text = total == null || total <= 0
        ? ''
        : formatThousands(total, decimals: 2);
    _unitController.text = 'kg';
  }

  @override
  void dispose() {
    _productController.dispose();
    _customActivityController.dispose();
    _quantityController.dispose();
    _dosePerPalmController.dispose();
    _unitController.dispose();
    _costController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final fertilizerOption = _selectedFertilizerOption;
    final isFertilizing = _type == FarmCareType.pemupukan;
    final isManualFertilizerDose =
        isFertilizing && (_isManualDose || fertilizerOption == null);
    final dosePerPalm = isManualFertilizerDose
        ? _optionalNumber(_dosePerPalmController.text)
        : null;
    Navigator.pop(
      context,
      _CareDraft(
        type: _type,
        date: _date,
        productName: isFertilizing && fertilizerOption != null
            ? '${fertilizerOption.name} · Semester $_selectedSemester'
            : _optional(_productController.text),
        customActivityName: _type == FarmCareType.lainnya
            ? _optional(_customActivityController.text)
            : null,
        quantity: dosePerPalm == null
            ? _optionalNumber(_quantityController.text)
            : dosePerPalm * _manualPalmCount,
        dosePerPalm: dosePerPalm,
        unit:
            isFertilizing &&
                (fertilizerOption != null || isManualFertilizerDose)
            ? 'kg'
            : _optional(_unitController.text),
        cost: _optionalNumber(_costController.text) ?? 0,
        notes: _optional(_notesController.text),
      ),
    );
  }

  _FertilizerTaskOption? get _selectedFertilizerOption {
    for (final option in _fertilizerGuide?.options ?? const []) {
      if (option.code == _selectedFertilizerCode) return option;
    }
    return null;
  }

  void _selectFertilizer(String? code) {
    setState(() {
      _selectedFertilizerCode = code;
      _syncFertilizerQuantity();
    });
  }

  void _selectSemester(int? semester) {
    if (semester == null) return;
    setState(() {
      _selectedSemester = semester;
      _syncFertilizerQuantity();
    });
  }

  List<Widget> _buildFertilizerFields() {
    if (_isLoadingFertilizerGuide) {
      return const [
        Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Center(child: CircularProgressIndicator()),
        ),
        Text('Memuat pilihan pupuk sesuai jenis tanah kebun…'),
      ];
    }
    if (_fertilizerGuideError != null) {
      return [
        Text(
          'Panduan pupuk belum dapat dimuat: $_fertilizerGuideError',
          style: const TextStyle(color: SawitQColors.orangeDark),
        ),
        TextButton.icon(
          onPressed: () {
            setState(() {
              _isLoadingFertilizerGuide = true;
              _fertilizerGuideError = null;
            });
            _loadFertilizerGuide();
          },
          icon: const Icon(Icons.refresh),
          label: const Text('Coba muat pilihan pupuk lagi'),
        ),
        ..._buildManualFertilizerFields(includeProduct: true),
      ];
    }
    final guide = _fertilizerGuide;
    if (guide == null || guide.options.isEmpty) {
      return [
        const Text(
          'Belum ada data pupuk untuk jenis tanah ini. Periksa migration panduan pupuk di Supabase.',
          style: TextStyle(color: SawitQColors.orangeDark),
        ),
        ..._buildManualFertilizerFields(includeProduct: true),
      ];
    }
    final options = guide.options;
    final currentCode =
        options.any((option) => option.code == _selectedFertilizerCode)
        ? _selectedFertilizerCode
        : options.first.code;
    final selected = options.firstWhere((option) => option.code == currentCode);
    final amount = selected.amountForSemester(_selectedSemester);
    return [
      DropdownButtonFormField<int>(
        initialValue: _selectedSemester,
        decoration: const InputDecoration(
          labelText: 'Jadwal pemupukan',
          prefixIcon: Icon(Icons.event_repeat_rounded),
        ),
        items: const [
          DropdownMenuItem(value: 1, child: Text('Semester 1')),
          DropdownMenuItem(value: 2, child: Text('Semester 2')),
        ],
        onChanged: _selectSemester,
      ),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(
        initialValue: currentCode,
        decoration: InputDecoration(
          labelText:
              'Jenis pupuk (${widget.farm.soilType == 'peat' ? 'gambut' : 'mineral'})',
          prefixIcon: const Icon(Icons.grass_outlined),
        ),
        items: options
            .map(
              (option) => DropdownMenuItem(
                value: option.code,
                child: Text(
                  '${option.name} · ${formatThousands(option.amountForSemester(_selectedSemester), decimals: 2)} kg',
                ),
              ),
            )
            .toList(),
        onChanged: _selectFertilizer,
      ),
      const SizedBox(height: 12),
      SegmentedButton<bool>(
        segments: [
          const ButtonSegment<bool>(
            value: false,
            icon: Icon(Icons.auto_awesome_outlined),
            label: Text('Otomatis'),
          ),
          const ButtonSegment<bool>(
            value: true,
            icon: Icon(Icons.edit_outlined),
            label: Text('Manual'),
          ),
        ],
        selected: {_isManualDose},
        onSelectionChanged: (selection) {
          setState(() {
            _isManualDose = selection.first;
            if (_isManualDose) {
              _syncManualDoseTotal();
            } else {
              _syncFertilizerQuantity();
            }
          });
        },
        showSelectedIcon: false,
        expandedInsets: EdgeInsets.zero,
      ),
      const SizedBox(height: 12),
      if (_isManualDose || amount <= 0)
        ..._buildManualFertilizerFields(includeProduct: false)
      else
        TextFormField(
          controller: _quantityController,
          readOnly: true,
          decoration: InputDecoration(
            labelText: 'Kebutuhan otomatis · $_selectedSemester semester',
            suffixText: 'kg',
            prefixIcon: const Icon(Icons.calculate_outlined),
            helperText:
                'Dihitung untuk ${formatThousands(guide.includedPalmCount)} pokok sesuai kelompok umur.',
          ),
        ),
      const SizedBox(height: 6),
      const Text(
        'Dosis mengikuti tabel acuan indikatif. Validasi dengan analisis tanah/daun atau agronom setempat.',
        style: TextStyle(color: SawitQColors.mutedText, fontSize: 11),
      ),
      if (guide.excludedPalmCount > 0) ...[
        const SizedBox(height: 6),
        Text(
          '${formatThousands(guide.excludedPalmCount)} pokok belum masuk hitungan dosis karena umur belum sesuai / belum tercatat.',
          style: const TextStyle(color: SawitQColors.mutedText, fontSize: 11),
        ),
      ],
    ];
  }

  List<Widget> _buildManualProductAndQuantity() => [
    const SizedBox(height: 12),
    TextFormField(
      controller: _productController,
      maxLength: 160,
      decoration: const InputDecoration(
        labelText: 'Produk / bahan (opsional)',
        prefixIcon: Icon(Icons.inventory_2_outlined),
      ),
      validator: (value) => _validateLength(value, 160, 'Produk'),
    ),
    const SizedBox(height: 12),
    Row(
      children: [
        Expanded(
          child: TextFormField(
            controller: _quantityController,
            inputFormatters: const [
              ThousandsInputFormatter(allowDecimal: true),
            ],
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Jumlah digunakan (opsional)',
              prefixIcon: Icon(Icons.scale_outlined),
            ),
            validator: _validateOptionalNumber,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: TextFormField(
            controller: _unitController,
            maxLength: 32,
            decoration: const InputDecoration(
              labelText: 'Satuan',
              hintText: 'kg / liter',
              prefixIcon: Icon(Icons.straighten_rounded),
            ),
            validator: (value) => _validateLength(value, 32, 'Satuan'),
          ),
        ),
      ],
    ),
  ];

  List<Widget> _buildManualFertilizerFields({required bool includeProduct}) => [
    if (includeProduct) ...[
      TextFormField(
        controller: _productController,
        maxLength: 160,
        decoration: const InputDecoration(
          labelText: 'Jenis pupuk',
          prefixIcon: Icon(Icons.grass_outlined),
        ),
        validator: (value) => _validateLength(value, 160, 'Jenis pupuk'),
      ),
      const SizedBox(height: 12),
    ],
    TextFormField(
      controller: _dosePerPalmController,
      inputFormatters: const [ThousandsInputFormatter(allowDecimal: true)],
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: const InputDecoration(
        labelText: 'Dosis per pokok',
        suffixText: 'kg/pokok',
        prefixIcon: Icon(Icons.grass_outlined),
        helperText:
            'Isi dosis untuk satu pokok; total kebun dihitung otomatis.',
      ),
      onChanged: (_) => _syncManualDoseTotal(),
      validator: _validateRequiredPositiveNumber,
    ),
    const SizedBox(height: 12),
    TextFormField(
      controller: _quantityController,
      readOnly: true,
      decoration: InputDecoration(
        labelText: 'Total kebutuhan kebun',
        suffixText: 'kg',
        prefixIcon: const Icon(Icons.inventory_2_outlined),
        helperText:
            '${formatThousands(_manualPalmCount)} pokok tercatat di kebun × dosis per pokok',
      ),
    ),
  ];

  String? _validateOptionalNumber(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final number = parseGroupedNumber(value);
    if (number == null || number <= 0 || number > 9999999999.99) {
      return 'Masukkan angka lebih dari 0 (maksimal 9.999.999.999,99).';
    }
    return null;
  }

  String? _validateRequiredPositiveNumber(String? value) {
    if (_manualPalmCount <= 0) {
      return 'Lengkapi jumlah pokok normal atau sisipan pada data kebun.';
    }
    final dose = parseGroupedNumber(value ?? '');
    if (dose == null || dose <= 0) {
      return 'Masukkan dosis lebih dari 0 kg per pokok.';
    }
    if (dose > 99999999.9999 || dose * _manualPalmCount > 9999999999.99) {
      return 'Total dosis melebihi batas angka yang dapat disimpan.';
    }
    return null;
  }

  String? _validateCost(String? value) {
    final cost = parseGroupedNumber(value ?? '');
    if (cost == null || cost < 0 || cost > 99999999999.99) {
      return 'Biaya maksimal Rp99.999.999.999,99.';
    }
    return null;
  }

  String? _validateLength(String? value, int maxLength, String label) {
    if ((value?.trim().length ?? 0) > maxLength) {
      return '$label maksimal $maxLength karakter.';
    }
    return null;
  }

  String? _validateCustomActivity(String? value) {
    if (_type != FarmCareType.lainnya) return null;
    final name = value?.trim() ?? '';
    if (name.isEmpty) return 'Tuliskan nama perawatan.';
    if (name.length > 120) return 'Maksimal 120 karakter.';
    return null;
  }

  String? _optional(String value) => value.trim().isEmpty ? null : value.trim();

  double? _optionalNumber(String value) =>
      value.trim().isEmpty ? null : parseGroupedNumber(value)!;

  Future<void> _pickDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (selected != null) setState(() => _date = selected);
  }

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
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: SawitQColors.paleGreen,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      const CircleAvatar(
                        backgroundColor: SawitQColors.forest,
                        child: Icon(
                          Icons.task_alt_rounded,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.initial == null
                                  ? 'Catat pelaksanaan'
                                  : 'Edit pelaksanaan',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: SawitQColors.text,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              widget.farm.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: SawitQColors.mutedText,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<FarmCareType>(
                  initialValue: _type,
                  decoration: const InputDecoration(
                    labelText: 'Jenis perawatan',
                    prefixIcon: Icon(Icons.category_outlined),
                  ),
                  items: FarmCareType.values
                      .map(
                        (type) => DropdownMenuItem(
                          value: type,
                          child: Text(type.label),
                        ),
                      )
                      .toList(),
                  onChanged: (type) => setState(() {
                    final previousType = _type;
                    _type = type ?? FarmCareType.pemupukan;
                    if (_type != FarmCareType.lainnya) {
                      _customActivityController.clear();
                    }
                    if (previousType == FarmCareType.pemupukan &&
                        _type != FarmCareType.pemupukan) {
                      _quantityController.clear();
                      _dosePerPalmController.clear();
                      _unitController.clear();
                      _isManualDose = false;
                    } else if (_type == FarmCareType.pemupukan) {
                      _syncFertilizerQuantity();
                    }
                  }),
                ),
                if (_type == FarmCareType.lainnya) ...[
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _customActivityController,
                    autofocus: true,
                    textCapitalization: TextCapitalization.sentences,
                    maxLength: 120,
                    decoration: const InputDecoration(
                      labelText: 'Nama perawatan',
                      hintText: 'Contoh: Pengendalian hama tikus',
                      prefixIcon: Icon(Icons.edit_note_rounded),
                    ),
                    validator: _validateCustomActivity,
                  ),
                ],
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _pickDate,
                  icon: const Icon(Icons.calendar_today_outlined),
                  label: Text(
                    'Tanggal pelaksanaan: ${_date.day.toString().padLeft(2, '0')}/${_date.month.toString().padLeft(2, '0')}/${_date.year}',
                  ),
                ),
                const SizedBox(height: 12),
                if (_type == FarmCareType.pemupukan)
                  ..._buildFertilizerFields()
                else
                  ..._buildManualProductAndQuantity(),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _costController,
                  inputFormatters: const [
                    ThousandsInputFormatter(allowDecimal: true),
                  ],
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Biaya',
                    prefixIcon: Icon(Icons.payments_outlined),
                    prefixText: 'Rp ',
                  ),
                  validator: _validateCost,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _notesController,
                  minLines: 2,
                  maxLines: 3,
                  maxLength: 1000,
                  decoration: const InputDecoration(
                    labelText: 'Catatan (opsional)',
                    prefixIcon: Icon(Icons.notes_rounded),
                    alignLabelWithHint: true,
                  ),
                  validator: (value) => _validateLength(value, 1000, 'Catatan'),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 50,
                  child: FilledButton.icon(
                    onPressed: _save,
                    icon: const Icon(Icons.save_outlined),
                    label: Text(
                      widget.initial == null
                          ? 'Simpan pelaksanaan'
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
