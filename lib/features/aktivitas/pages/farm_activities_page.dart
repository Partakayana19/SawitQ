import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../theme/sawitq_theme.dart';
import '../../farms/data/farm_repository.dart';
import '../../farms/models/palm_farm.dart';
import '../../farms/pages/farm_management_page.dart';
import '../../panen/data/farm_harvest_repository.dart';
import '../../panen/models/farm_harvest_record.dart';
import '../../panen/pages/farm_harvest_page.dart';
import '../../perawatan/data/farm_care_repository.dart';
import '../../perawatan/models/farm_care_activity.dart';
import '../../perawatan/pages/farm_care_page.dart';
import '../../shared/utils/number_format.dart';

enum _ActivityGrouping { daily, monthly, yearly }

class FarmActivitiesPage extends StatefulWidget {
  const FarmActivitiesPage({
    required this.ownerId,
    required this.roleLabel,
    super.key,
  });

  final String ownerId;
  final String roleLabel;

  @override
  State<FarmActivitiesPage> createState() => _FarmActivitiesPageState();
}

class _FarmActivitiesPageState extends State<FarmActivitiesPage> {
  late final FarmRepository _farmRepository;
  late final FarmCareRepository _careRepository;
  late final FarmHarvestRepository _harvestRepository;
  List<_FarmActivityEntry> _entries = const [];
  List<PalmFarm> _farms = const [];
  bool _isLoading = true;
  String? _errorMessage;
  _ActivityGrouping _grouping = _ActivityGrouping.daily;

  @override
  void initState() {
    super.initState();
    final client = Supabase.instance.client;
    _farmRepository = FarmRepository(client);
    _careRepository = FarmCareRepository(client);
    _harvestRepository = FarmHarvestRepository(client);
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final farms = await _farmRepository.fetchForOwner(widget.ownerId);
      final resultSets = await Future.wait(
        farms.map((farm) async {
          final results = await Future.wait([
            _careRepository.fetchForFarm(farm.id),
            _harvestRepository.fetchForFarm(farm.id),
          ]);
          return (
            farm: farm,
            care: results[0] as List<FarmCareActivity>,
            harvest: results[1] as List<FarmHarvestRecord>,
          );
        }),
      );
      final entries = <_FarmActivityEntry>[];
      for (final result in resultSets) {
        entries.addAll(
          result.care.map(
            (activity) => _FarmActivityEntry.fromCare(result.farm, activity),
          ),
        );
        entries.addAll(
          result.harvest.map(
            (record) => _FarmActivityEntry.fromHarvest(result.farm, record),
          ),
        );
      }
      entries.sort((a, b) => b.date.compareTo(a.date));
      if (!mounted) return;
      setState(() {
        _farms = farms;
        _entries = entries;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage =
            'Aktivitas belum dapat dimuat. Pastikan migration perawatan dan panen sudah diterapkan.';
      });
      debugPrint('Load farm activities failed: $error');
    }
  }

  Future<void> _openFarmActivity({required bool harvest}) async {
    if (_farms.isEmpty) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => FarmManagementPage(
            ownerId: widget.ownerId,
            roleLabel: widget.roleLabel,
          ),
        ),
      );
      if (mounted) await _load();
      return;
    }

    final farm = await showModalBottomSheet<PalmFarm>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => _FarmPickerSheet(
        farms: _farms,
        title: harvest
            ? 'Pilih kebun untuk catat panen'
            : 'Pilih kebun untuk perawatan',
        icon: harvest ? Icons.agriculture_outlined : Icons.checklist_outlined,
      ),
    );
    if (farm == null || !mounted) return;

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            harvest ? FarmHarvestPage(farm: farm) : FarmCarePage(farm: farm),
      ),
    );
    if (mounted) await _load();
  }

  Future<void> _openEntry(_FarmActivityEntry entry) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => entry.isHarvest
            ? FarmHarvestPage(farm: entry.farm)
            : FarmCarePage(farm: entry.farm),
      ),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final todayCount = _entries.where((entry) => _isToday(entry.date)).length;
    final groups = _groupEntries();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          const Text(
            'Aktivitas',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 5),
          const Text(
            'Catatan perawatan dan panen yang terhubung ke kebun.',
            style: TextStyle(color: SawitQColors.mutedText, fontSize: 13),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _ActivityAction(
                  title: 'Panen TBS',
                  icon: Icons.add_circle_outline,
                  onTap: () => _openFarmActivity(harvest: true),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _ActivityAction(
                  title: 'Perawatan Kebun',
                  icon: Icons.add_task,
                  onTap: () => _openFarmActivity(harvest: false),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Riwayat aktivitas',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
              ),
              if (!_isLoading)
                Text(
                  '$todayCount hari ini • ${_entries.length} total',
                  style: const TextStyle(
                    color: SawitQColors.forest,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 9),
          SegmentedButton<_ActivityGrouping>(
            segments: const [
              ButtonSegment(
                value: _ActivityGrouping.daily,
                label: Text('Harian'),
                icon: Icon(Icons.today_outlined),
              ),
              ButtonSegment(
                value: _ActivityGrouping.monthly,
                label: Text('Bulanan'),
                icon: Icon(Icons.calendar_view_month_outlined),
              ),
              ButtonSegment(
                value: _ActivityGrouping.yearly,
                label: Text('Tahunan'),
                icon: Icon(Icons.calendar_month_outlined),
              ),
            ],
            showSelectedIcon: false,
            selected: {_grouping},
            onSelectionChanged: (selection) {
              setState(() => _grouping = selection.first);
            },
          ),
          const SizedBox(height: 12),
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.all(28),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_errorMessage != null)
            _ActivityLoadError(message: _errorMessage!, onRetry: _load)
          else if (_farms.isEmpty)
            _NoFarmActivity(onAddFarm: () => _openFarmActivity(harvest: false))
          else if (_entries.isEmpty)
            const _EmptyFarmActivities()
          else
            ...groups.expand(
              (group) => [
                Padding(
                  padding: const EdgeInsets.fromLTRB(2, 8, 2, 9),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          group.label,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: SawitQColors.forest,
                          ),
                        ),
                      ),
                      Text(
                        '${group.entries.length} aktivitas',
                        style: const TextStyle(
                          fontSize: 10,
                          color: SawitQColors.mutedText,
                        ),
                      ),
                    ],
                  ),
                ),
                ...group.entries.map(
                  (entry) => _FarmActivityCard(
                    entry: entry,
                    onTap: () => _openEntry(entry),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  bool _isToday(DateTime date) {
    final now = DateTime.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }

  List<_ActivityGroup> _groupEntries() {
    final grouped = <String, List<_FarmActivityEntry>>{};
    for (final entry in _entries) {
      final key = switch (_grouping) {
        _ActivityGrouping.daily =>
          '${entry.date.year}-${entry.date.month}-${entry.date.day}',
        _ActivityGrouping.monthly => '${entry.date.year}-${entry.date.month}',
        _ActivityGrouping.yearly => '${entry.date.year}',
      };
      grouped.putIfAbsent(key, () => []).add(entry);
    }
    return grouped.values.map((items) {
      final date = items.first.date;
      final label = switch (_grouping) {
        _ActivityGrouping.daily => _dailyLabel(date),
        _ActivityGrouping.monthly => '${_monthName(date.month)} ${date.year}',
        _ActivityGrouping.yearly => 'Tahun ${date.year}',
      };
      return _ActivityGroup(label: label, entries: items);
    }).toList();
  }

  String _dailyLabel(DateTime date) {
    if (_isToday(date)) return 'Hari ini';
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    if (date.year == yesterday.year &&
        date.month == yesterday.month &&
        date.day == yesterday.day) {
      return 'Kemarin';
    }
    return '${date.day.toString().padLeft(2, '0')} ${_monthName(date.month)} ${date.year}';
  }

  String _monthName(int month) => const [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ][month - 1];
}

class _ActivityGroup {
  const _ActivityGroup({required this.label, required this.entries});

  final String label;
  final List<_FarmActivityEntry> entries;
}

class _FarmActivityEntry {
  const _FarmActivityEntry({
    required this.farm,
    required this.date,
    required this.title,
    required this.status,
    required this.detail,
    required this.icon,
    required this.isHarvest,
    this.periodStartDate,
    this.periodEndDate,
  });

  final PalmFarm farm;
  final DateTime date;
  final String title;
  final String status;
  final String detail;
  final IconData icon;
  final bool isHarvest;
  final DateTime? periodStartDate;
  final DateTime? periodEndDate;

  factory _FarmActivityEntry.fromCare(
    PalmFarm farm,
    FarmCareActivity activity,
  ) => _FarmActivityEntry(
    farm: farm,
    date: activity.status == 'selesai' && activity.completedAt != null
        ? activity.completedAt!
        : activity.date,
    title: activity.customActivityName ?? activity.type.label,
    status: activity.status == 'selesai' ? 'Selesai' : 'Direncanakan',
    detail: [
      if ((activity.productName ?? '').isNotEmpty) activity.productName!,
      if (activity.quantity != null)
        'Rencana ${formatThousands(activity.quantity!, decimals: activity.quantity! % 1 == 0 ? 0 : 1)} ${activity.unit ?? ''}'
            .trim(),
      if (activity.actualQuantity != null)
        'Aktual ${formatThousands(activity.actualQuantity!, decimals: activity.actualQuantity! % 1 == 0 ? 0 : 1)} ${activity.unit ?? ''}'
            .trim(),
      if (activity.actualCost != null)
        'Biaya aktual Rp ${formatThousands(activity.actualCost!)} (rencana Rp ${formatThousands(activity.cost)})',
      if ((activity.notes ?? '').isNotEmpty) activity.notes!,
      if (activity.status == 'selesai')
        'Tanggal rencana: ${_fullDate(activity.date)}',
      if ((activity.completionNotes ?? '').isNotEmpty)
        'Hasil: ${activity.completionNotes!}',
    ].join(' • '),
    icon: switch (activity.type) {
      FarmCareType.pemupukan => Icons.grass,
      FarmCareType.penyemprotan => Icons.water_drop_outlined,
      FarmCareType.kastrasi => Icons.content_cut_outlined,
      FarmCareType.sanitasi => Icons.cleaning_services_outlined,
      FarmCareType.pruning => Icons.content_cut_outlined,
      FarmCareType.lainnya => Icons.build_outlined,
    },
    isHarvest: false,
  );

  factory _FarmActivityEntry.fromHarvest(
    PalmFarm farm,
    FarmHarvestRecord record,
  ) => _FarmActivityEntry(
    farm: farm,
    date: record.date,
    title: record.method.label,
    status: record.weightKg != null
        ? '${formatThousands(record.weightKg!, decimals: record.weightKg! % 1 == 0 ? 0 : 1)} kg'
        : '${record.bunchCount ?? 0} tandan',
    detail: [
      if ((record.tphName ?? '').isNotEmpty) 'TPH ${record.tphName}',
      if (record.bunchCount != null)
        '${formatThousands(record.bunchCount!)} tandan',
      if (record.shareCount != null)
        '${formatThousands(record.shareCount!)} bagian',
      if ((record.notes ?? '').isNotEmpty) record.notes!,
    ].join(' • '),
    icon: Icons.agriculture_outlined,
    isHarvest: true,
    periodStartDate: record.periodStartDate,
    periodEndDate: record.periodEndDate,
  );
}

String _fullDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

class _ActivityAction extends StatelessWidget {
  const _ActivityAction({
    required this.title,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(18),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        height: 74,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: SawitQColors.border),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: SawitQColors.forest, size: 22),
            const SizedBox(height: 5),
            Text(
              title,
              style: const TextStyle(
                color: SawitQColors.text,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _FarmPickerSheet extends StatelessWidget {
  const _FarmPickerSheet({
    required this.farms,
    required this.title,
    required this.icon,
  });

  final List<PalmFarm> farms;
  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .72,
      ),
      decoration: const BoxDecoration(
        color: SawitQColors.canvas,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
            child: Row(
              children: [
                Icon(icon, color: SawitQColors.forest),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
              itemCount: farms.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final farm = farms[index];
                return Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(15),
                  child: ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                      side: const BorderSide(color: SawitQColors.border),
                    ),
                    leading: const CircleAvatar(
                      backgroundColor: SawitQColors.paleGreen,
                      child: Icon(
                        Icons.forest_outlined,
                        color: SawitQColors.forest,
                      ),
                    ),
                    title: Text(
                      farm.name,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Text(
                      '${farm.areaHectares.toStringAsFixed(2)} ha • ${farm.address}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.pop(context, farm),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}

class _FarmActivityCard extends StatelessWidget {
  const _FarmActivityCard({required this.entry, required this.onTap});

  final _FarmActivityEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = entry.isHarvest
        ? SawitQColors.orangeDark
        : SawitQColors.forest;
    final dateText =
        entry.periodStartDate != null && entry.periodEndDate != null
        ? _formatPeriod(entry.periodStartDate!, entry.periodEndDate!)
        : _formatDate(entry.date);
    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
        leading: CircleAvatar(
          backgroundColor: entry.isHarvest
              ? SawitQColors.orangeSoft
              : SawitQColors.paleGreen,
          child: Icon(entry.icon, color: color, size: 20),
        ),
        title: Text(
          entry.title,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry.farm.name,
                style: const TextStyle(
                  color: SawitQColors.forest,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                entry.detail.isEmpty ? dateText : '$dateText • ${entry.detail}',
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: SawitQColors.mutedText,
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ),
        trailing: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 105),
          child: Text(
            entry.status,
            textAlign: TextAlign.end,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    if (date.year == now.year &&
        date.month == now.month &&
        date.day == now.day) {
      return 'Hari ini';
    }
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  String _formatPeriod(DateTime start, DateTime end) {
    String format(DateTime date) =>
        '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year}';
    if (start.year == end.year &&
        start.month == end.month &&
        start.day == end.day) {
      return format(start);
    }
    return '${format(start)}–${format(end)}';
  }
}

class _NoFarmActivity extends StatelessWidget {
  const _NoFarmActivity({required this.onAddFarm});

  final VoidCallback onAddFarm;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: SawitQColors.border),
    ),
    child: Column(
      children: [
        const Icon(Icons.forest_outlined, size: 34, color: SawitQColors.leaf),
        const SizedBox(height: 9),
        const Text(
          'Tambahkan kebun terlebih dahulu',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 5),
        const Text(
          'Setiap catatan aktivitas akan dikaitkan ke salah satu kebunmu.',
          textAlign: TextAlign.center,
          style: TextStyle(color: SawitQColors.mutedText, fontSize: 11),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: onAddFarm,
          icon: const Icon(Icons.add_rounded),
          label: const Text('Tambah kebun'),
        ),
      ],
    ),
  );
}

class _EmptyFarmActivities extends StatelessWidget {
  const _EmptyFarmActivities();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(28),
    child: Column(
      children: [
        Icon(Icons.event_note_outlined, size: 36, color: SawitQColors.leaf),
        SizedBox(height: 10),
        Text('Belum ada aktivitas pada kebunmu'),
        SizedBox(height: 4),
        Text(
          'Catat panen TBS atau perawatan kebun untuk mulai membuat riwayat.',
          textAlign: TextAlign.center,
          style: TextStyle(color: SawitQColors.mutedText, fontSize: 11),
        ),
      ],
    ),
  );
}

class _ActivityLoadError extends StatelessWidget {
  const _ActivityLoadError({required this.message, required this.onRetry});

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
