import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../theme/sawitq_theme.dart';
import '../../farms/data/farm_document_repository.dart';
import '../../organization_members/data/organization_member_repository.dart';
import '../../organization_members/models/organization_member.dart';
import '../../perawatan/data/farm_care_repository.dart';
import '../../perawatan/models/farm_care_activity.dart';
import '../../shared/utils/supabase_error_message.dart';
import '../../shared/utils/number_format.dart';
import '../../weather/widgets/bmkg_region_picker.dart';
import '../data/farm_repository.dart';
import '../models/palm_farm.dart';
import 'farm_detail_page.dart';

class FarmManagementPage extends StatelessWidget {
  const FarmManagementPage({
    required this.ownerId,
    required this.roleLabel,
    this.embedded = false,
    this.allowMemberAssociation = false,
    super.key,
  });

  final String ownerId;
  final String roleLabel;
  final bool embedded;
  final bool allowMemberAssociation;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: embedded ? null : AppBar(title: const Text('Kelola Kebun')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: FarmManagementContent(
              ownerId: ownerId,
              roleLabel: roleLabel,
              allowMemberAssociation: allowMemberAssociation,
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
    this.allowMemberAssociation = false,
    super.key,
  });

  final String ownerId;
  final String roleLabel;
  final bool allowMemberAssociation;

  @override
  State<FarmManagementContent> createState() => _FarmManagementContentState();
}

class _FarmManagementContentState extends State<FarmManagementContent> {
  late final FarmRepository _repository;
  late final FarmDocumentRepository _documentRepository;
  late final FarmCareRepository _careRepository;
  List<PalmFarm> _farms = const [];
  List<OrganizationMember> _members = const [];
  Map<String, FarmCarePeriodSummary> _careSummaries = const {};
  Set<String> _farmsWithDocuments = const {};
  bool _careStatusUnavailable = false;
  bool _documentStatusUnavailable = false;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final client = Supabase.instance.client;
    _repository = FarmRepository(client);
    _documentRepository = FarmDocumentRepository(client);
    _careRepository = FarmCareRepository(client);
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final farms = await _repository.fetchForOwner(widget.ownerId);
      var careSummaries = const <String, FarmCarePeriodSummary>{};
      var farmsWithDocuments = const <String>{};
      var careStatusUnavailable = false;
      var documentStatusUnavailable = false;
      final farmIds = farms.map((farm) => farm.id).toList();
      if (farmIds.isNotEmpty) {
        final careFuture = _careRepository.fetchCompletionSummaryForFarms(
          farmIds: farmIds,
          referenceDate: DateTime.now(),
        );
        final documentsFuture = _documentRepository.fetchFarmIdsWithDocuments(
          farmIds,
        );
        try {
          careSummaries = await careFuture;
        } catch (error) {
          careStatusUnavailable = true;
          debugPrint('SawitQ farm care status failed: $error');
        }
        try {
          farmsWithDocuments = await documentsFuture;
        } catch (error) {
          documentStatusUnavailable = true;
          debugPrint('SawitQ farm document status failed: $error');
        }
      }
      var members = _members;
      if (widget.allowMemberAssociation) {
        try {
          members = await OrganizationMemberRepository(
            Supabase.instance.client,
          ).fetchForOrganization(widget.ownerId);
        } catch (error) {
          debugPrint('SawitQ member list for farm form failed: $error');
        }
      }
      if (!mounted) return;
      setState(() {
        _farms = farms;
        _members = members;
        _careSummaries = careSummaries;
        _farmsWithDocuments = farmsWithDocuments;
        _careStatusUnavailable = careStatusUnavailable;
        _documentStatusUnavailable = documentStatusUnavailable;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage =
            'Data kebun belum dapat dimuat. Pastikan migration kebun sudah diterapkan dan koneksi tersedia.';
      });
    }
  }

  Future<void> _addFarm() async {
    final draft = await showFarmCreationSheet(
      context,
      members: _members,
      allowMemberAssociation: widget.allowMemberAssociation,
    );
    if (draft == null || !mounted) return;

    try {
      await _repository.createFarm(
        name: draft.name,
        areaHectares: draft.areaHectares,
        address: draft.address,
        bmkgAdm4Code: draft.bmkgAdm4Code,
        bmkgLocationLabel: draft.bmkgLocationLabel,
        memberId: draft.memberId,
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
        bmkgAdm4Code: draft.bmkgAdm4Code,
        bmkgLocationLabel: draft.bmkgLocationLabel,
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

  Future<void> _showCareDetails(
    PalmFarm farm, {
    required bool currentMonth,
  }) async {
    try {
      final activities = await _careRepository.fetchForFarm(farm.id);
      final now = DateTime.now();
      final completedActivities =
          activities.where((activity) {
            if (activity.status != 'selesai' || activity.completedAt == null) {
              return false;
            }
            final completedAt = activity.completedAt!;
            return completedAt.year == now.year &&
                (!currentMonth || completedAt.month == now.month);
          }).toList()..sort((a, b) {
            final aDate = a.completedAt ?? a.date;
            final bDate = b.completedAt ?? b.date;
            return bDate.compareTo(aDate);
          });
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => _FarmCareDetailsDialog(
          farmName: farm.name,
          periodLabel: currentMonth ? 'bulan ini' : 'tahun ini',
          activities: completedActivities,
        ),
      );
    } catch (error) {
      if (mounted) {
        _showMessage(
          'Detail perawatan belum dapat dimuat: ${userFacingSupabaseError(error)}',
        );
      }
    }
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
                onMonthlyCareTap: () =>
                    _showCareDetails(farm, currentMonth: true),
                onYearlyCareTap: () =>
                    _showCareDetails(farm, currentMonth: false),
                careSummary: _careSummaries[farm.id],
                careStatusUnavailable: _careStatusUnavailable,
                hasDocuments: _farmsWithDocuments.contains(farm.id),
                documentStatusUnavailable: _documentStatusUnavailable,
                memberName: _members
                    .where((member) => member.id == farm.memberId)
                    .map((member) => member.name)
                    .firstOrNull,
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
    required this.careSummary,
    required this.careStatusUnavailable,
    required this.hasDocuments,
    required this.documentStatusUnavailable,
    this.memberName,
    required this.onOpen,
    required this.onMonthlyCareTap,
    required this.onYearlyCareTap,
    required this.onEdit,
    required this.onDelete,
  });

  final PalmFarm farm;
  final FarmCarePeriodSummary? careSummary;
  final bool careStatusUnavailable;
  final bool hasDocuments;
  final bool documentStatusUnavailable;
  final String? memberName;
  final VoidCallback onOpen;
  final VoidCallback onMonthlyCareTap;
  final VoidCallback onYearlyCareTap;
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
                if (memberName != null) ...[
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      const Icon(
                        Icons.person_outline_rounded,
                        size: 16,
                        color: SawitQColors.forest,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Anggota: $memberName',
                        style: const TextStyle(
                          color: SawitQColors.forest,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ],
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
                const SizedBox(height: 12),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    _FarmStatusChip(
                      icon: Icons.event_available_rounded,
                      label: careStatusUnavailable
                          ? 'Perawatan bulan ini: —'
                          : 'Bulan ini: ${careSummary?.monthlyCount ?? 0} perawatan',
                      unavailable: careStatusUnavailable,
                      onTap: careStatusUnavailable ? null : onMonthlyCareTap,
                    ),
                    _FarmStatusChip(
                      icon: Icons.calendar_month_rounded,
                      label: careStatusUnavailable
                          ? 'Perawatan tahun ini: —'
                          : 'Tahun ini: ${careSummary?.yearlyCount ?? 0} perawatan',
                      unavailable: careStatusUnavailable,
                      onTap: careStatusUnavailable ? null : onYearlyCareTap,
                    ),
                    _FarmStatusChip(
                      icon: hasDocuments
                          ? Icons.folder_copy_rounded
                          : Icons.folder_off_outlined,
                      label: documentStatusUnavailable
                          ? 'Status dokumen: —'
                          : hasDocuments
                          ? 'Ada dokumen'
                          : 'Belum ada dokumen',
                      unavailable: documentStatusUnavailable,
                      highlighted: hasDocuments && !documentStatusUnavailable,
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

class _FarmStatusChip extends StatelessWidget {
  const _FarmStatusChip({
    required this.icon,
    required this.label,
    this.unavailable = false,
    this.highlighted = false,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final bool unavailable;
  final bool highlighted;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = unavailable
        ? SawitQColors.mutedText
        : highlighted
        ? SawitQColors.forest
        : SawitQColors.text;
    final background = unavailable
        ? SawitQColors.border.withValues(alpha: .45)
        : highlighted
        ? SawitQColors.paleGreen
        : const Color(0xFFF1F4F1);
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: foreground),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  color: foreground,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (onTap != null) ...[
                const SizedBox(width: 3),
                Icon(Icons.open_in_new_rounded, size: 11, color: foreground),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _FarmCareDetailsDialog extends StatelessWidget {
  const _FarmCareDetailsDialog({
    required this.farmName,
    required this.periodLabel,
    required this.activities,
  });

  final String farmName;
  final String periodLabel;
  final List<FarmCareActivity> activities;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: size.height * 0.82,
        ),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: SawitQColors.surface,
            borderRadius: BorderRadius.circular(26),
            boxShadow: const [
              BoxShadow(
                color: Color(0x260E3B2C),
                blurRadius: 32,
                offset: Offset(0, 14),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(20, 18, 14, 18),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFEAF4EC), Color(0xFFF4F8F3)],
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(
                        Icons.spa_rounded,
                        color: SawitQColors.forest,
                        size: 23,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Riwayat perawatan',
                            style: TextStyle(
                              color: SawitQColors.forest.withValues(alpha: .72),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: .3,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Perawatan $periodLabel',
                            style: const TextStyle(
                              color: SawitQColors.text,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Tutup',
                      onPressed: () => Navigator.pop(context),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: .75),
                        foregroundColor: SawitQColors.forest,
                      ),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                child: Row(
                  children: [
                    const Icon(
                      Icons.landscape_rounded,
                      color: SawitQColors.leaf,
                      size: 18,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        farmName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: SawitQColors.text,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: SawitQColors.paleGreen,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${activities.length} kegiatan',
                        style: const TextStyle(
                          color: SawitQColors.forest,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Flexible(
                fit: FlexFit.loose,
                child: activities.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(24, 18, 24, 28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 58,
                              height: 58,
                              decoration: const BoxDecoration(
                                color: Color(0xFFF1F4F1),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.event_busy_rounded,
                                color: SawitQColors.mutedText,
                                size: 26,
                              ),
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'Belum ada perawatan selesai',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: SawitQColors.text,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              'Aktivitas yang sudah diselesaikan akan tampil di sini.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.4,
                                color: SawitQColors.mutedText.withValues(
                                  alpha: .9,
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        itemCount: activities.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) =>
                            _CareDetailCard(activity: activities[index]),
                      ),
              ),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: SawitQColors.border)),
                ),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Selesai'),
                    style: TextButton.styleFrom(
                      foregroundColor: SawitQColors.forest,
                      textStyle: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CareDetailCard extends StatelessWidget {
  const _CareDetailCard({required this.activity});

  final FarmCareActivity activity;

  @override
  Widget build(BuildContext context) {
    final date = activity.completedAt ?? activity.date;
    final quantity = activity.actualQuantity ?? activity.quantity;
    final cost = activity.actualCost ?? activity.cost;
    final notes = activity.completionNotes ?? activity.notes;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: SawitQColors.border.withValues(alpha: .8)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x090E3B2C),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: SawitQColors.paleGreen,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  _iconFor(activity.type),
                  color: SawitQColors.forest,
                  size: 19,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      activity.customActivityName ?? activity.type.label,
                      style: const TextStyle(
                        color: SawitQColors.text,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}',
                      style: const TextStyle(
                        color: SawitQColors.mutedText,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF5ED),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.check_circle_rounded,
                      size: 12,
                      color: SawitQColors.forest,
                    ),
                    SizedBox(width: 4),
                    Text(
                      'Selesai',
                      style: TextStyle(
                        color: SawitQColors.forest,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if ((activity.productName ?? '').isNotEmpty) ...[
            const SizedBox(height: 11),
            _CareDetailLine(
              icon: Icons.inventory_2_outlined,
              label: 'Produk',
              value: activity.productName!,
            ),
          ],
          if (quantity != null) ...[
            const SizedBox(height: 7),
            _CareDetailLine(
              icon: Icons.scale_outlined,
              label: 'Jumlah',
              value:
                  '${formatThousands(quantity, decimals: quantity % 1 == 0 ? 0 : 1)} ${activity.unit ?? ''}'
                      .trim(),
            ),
          ],
          if (activity.dosePerPalm != null) ...[
            const SizedBox(height: 7),
            _CareDetailLine(
              icon: Icons.grass_rounded,
              label: 'Dosis',
              value:
                  '${formatThousands(activity.dosePerPalm!, decimals: 3)} ${activity.unit ?? ''}/pokok',
            ),
          ],
          if (cost > 0) ...[
            const SizedBox(height: 7),
            _CareDetailLine(
              icon: Icons.payments_outlined,
              label: 'Biaya',
              value: 'Rp ${formatThousands(cost)}',
            ),
          ],
          if ((notes ?? '').isNotEmpty) ...[
            const SizedBox(height: 11),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF5F7F4),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                notes!,
                style: const TextStyle(
                  color: SawitQColors.mutedText,
                  fontSize: 11,
                  height: 1.45,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  IconData _iconFor(FarmCareType type) => switch (type) {
    FarmCareType.pemupukan => Icons.grass_rounded,
    FarmCareType.penyemprotan => Icons.water_drop_outlined,
    FarmCareType.kastrasi => Icons.content_cut_rounded,
    FarmCareType.sanitasi => Icons.cleaning_services_outlined,
    FarmCareType.pruning => Icons.park_outlined,
    FarmCareType.lainnya => Icons.build_outlined,
  };
}

class _CareDetailLine extends StatelessWidget {
  const _CareDetailLine({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 15, color: SawitQColors.leaf),
      const SizedBox(width: 7),
      SizedBox(
        width: 52,
        child: Text(
          label,
          style: const TextStyle(
            color: SawitQColors.mutedText,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      Expanded(
        child: Text(
          value,
          style: const TextStyle(
            color: SawitQColors.text,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    ],
  );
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

class _BmkgLocationSelector extends StatelessWidget {
  const _BmkgLocationSelector({
    required this.locationLabel,
    required this.onTap,
  });

  final String? locationLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      OutlinedButton.icon(
        onPressed: onTap,
        icon: const Icon(Icons.cloud_outlined),
        label: Text(
          locationLabel == null ? 'Pilih lokasi BMKG' : 'Ubah lokasi BMKG',
        ),
        style: OutlinedButton.styleFrom(
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
        ),
      ),
      if (locationLabel != null) ...[
        const SizedBox(height: 7),
        Text(
          locationLabel!,
          style: const TextStyle(
            color: SawitQColors.forest,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ] else ...[
        const SizedBox(height: 5),
        const Text(
          'Opsional — pilih provinsi, kabupaten/kota, kecamatan, lalu desa/kelurahan.',
          style: TextStyle(
            color: SawitQColors.mutedText,
            fontSize: 10,
            height: 1.4,
          ),
        ),
      ],
    ],
  );
}

class FarmDraft {
  const FarmDraft({
    required this.name,
    required this.areaHectares,
    required this.address,
    required this.bmkgAdm4Code,
    required this.bmkgLocationLabel,
    required this.memberId,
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
  final String? bmkgAdm4Code;
  final String? bmkgLocationLabel;
  final String? memberId;
  final String soilType;
  final int plantingYear;
  final int normalCount;
  final int abnormalCount;
  final int sawitJantanCount;
  final List<Map<String, int>> sisipanBatches;
}

Future<FarmDraft?> showFarmCreationSheet(
  BuildContext context, {
  required List<OrganizationMember> members,
  required bool allowMemberAssociation,
  String? initialMemberId,
}) => showModalBottomSheet<FarmDraft>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  builder: (_) => _FarmFormSheet(
    members: members,
    allowMemberAssociation: allowMemberAssociation,
    initialMemberId: initialMemberId,
  ),
);

class _FarmFormSheet extends StatefulWidget {
  const _FarmFormSheet({
    required this.members,
    required this.allowMemberAssociation,
    this.initialMemberId,
  });

  final List<OrganizationMember> members;
  final bool allowMemberAssociation;
  final String? initialMemberId;

  @override
  State<_FarmFormSheet> createState() => _FarmFormSheetState();
}

class _FarmFormSheetState extends State<_FarmFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _areaController = TextEditingController();
  final _addressController = TextEditingController();
  String? _bmkgAdm4Code;
  String? _bmkgLocationLabel;
  String? _selectedMemberId;
  String _soilType = 'mineral';
  final _plantingYearController = TextEditingController(
    text: DateTime.now().year.toString(),
  );
  final _normalController = TextEditingController(text: '0');
  final _abnormalController = TextEditingController(text: '0');
  final _maleController = TextEditingController(text: '0');
  final List<_SisipanBatchDraftControllers> _sisipanBatches = [];

  @override
  void initState() {
    super.initState();
    _selectedMemberId = widget.initialMemberId;
  }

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

  Future<void> _selectBmkgLocation() async {
    final selection = await BmkgRegionPicker.show(context);
    if (selection == null || !mounted) return;
    setState(() {
      _bmkgAdm4Code = selection.adm4Code;
      _bmkgLocationLabel = selection.label;
    });
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    for (final batch in _sisipanBatches) {
      if (!(batch.formKey.currentState?.validate() ?? false)) return;
    }
    Navigator.pop(
      context,
      FarmDraft(
        name: _nameController.text.trim(),
        areaHectares: parseGroupedNumber(_areaController.text)!,
        address: _addressController.text.trim(),
        bmkgAdm4Code: _bmkgAdm4Code,
        bmkgLocationLabel: _bmkgLocationLabel,
        memberId: _selectedMemberId,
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
                if (widget.allowMemberAssociation) ...[
                  const SizedBox(height: 12),
                  if (widget.initialMemberId != null)
                    InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Anggota pemilik kebun',
                        prefixIcon: Icon(Icons.groups_outlined),
                      ),
                      child: Text(
                        widget.members
                            .firstWhere(
                              (member) => member.id == widget.initialMemberId,
                            )
                            .name,
                      ),
                    )
                  else
                    DropdownButtonFormField<String>(
                      initialValue: _selectedMemberId ?? '',
                      decoration: const InputDecoration(
                        labelText: 'Pemilik anggota',
                        prefixIcon: Icon(Icons.groups_outlined),
                        helperText:
                            'Pilih anggota terdaftar agar kebun tersinkron dengan datanya.',
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: '',
                          child: Text('Belum dikaitkan'),
                        ),
                        ...widget.members.map(
                          (member) => DropdownMenuItem(
                            value: member.id,
                            child: Text(
                              '${member.name} • ${member.farmNumber}',
                            ),
                          ),
                        ),
                      ],
                      onChanged: (value) => setState(
                        () => _selectedMemberId = value == null || value.isEmpty
                            ? null
                            : value,
                      ),
                    ),
                  if (widget.initialMemberId == null && widget.members.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 6, left: 12),
                      child: Text(
                        'Belum ada anggota terdaftar. Tambahkan anggota terlebih dahulu atau simpan kebun tanpa tautan.',
                        style: TextStyle(
                          color: SawitQColors.mutedText,
                          fontSize: 11,
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: 12),
                _BmkgLocationSelector(
                  locationLabel: _bmkgLocationLabel,
                  onTap: _selectBmkgLocation,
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
    required this.bmkgAdm4Code,
    required this.bmkgLocationLabel,
    required this.soilType,
    required this.plantingYear,
    required this.normalCount,
    required this.abnormalCount,
    required this.maleCount,
  });

  final String name;
  final double area;
  final String address;
  final String? bmkgAdm4Code;
  final String? bmkgLocationLabel;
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
  String? _bmkgAdm4Code;
  String? _bmkgLocationLabel;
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
    _bmkgAdm4Code = farm.bmkgAdm4Code;
    _bmkgLocationLabel = farm.bmkgLocationLabel;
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

  Future<void> _selectBmkgLocation() async {
    final selection = await BmkgRegionPicker.show(
      context,
      initialAdm4Code: _bmkgAdm4Code,
    );
    if (selection == null || !mounted) return;
    setState(() {
      _bmkgAdm4Code = selection.adm4Code;
      _bmkgLocationLabel = selection.label;
    });
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      _FarmEditDraft(
        name: _name.text.trim(),
        area: parseGroupedNumber(_area.text)!,
        address: _address.text.trim(),
        bmkgAdm4Code: _bmkgAdm4Code,
        bmkgLocationLabel: _bmkgLocationLabel,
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
              _BmkgLocationSelector(
                locationLabel: _bmkgLocationLabel,
                onTap: _selectBmkgLocation,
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
