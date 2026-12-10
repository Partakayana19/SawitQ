import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../farms/data/farm_repository.dart';
import '../../farms/models/palm_farm.dart';
import '../../panen/data/farm_harvest_repository.dart';
import '../../panen/models/farm_harvest_record.dart';
import '../../panen/pages/thermal_printer_settings_page.dart';
import '../../panen/services/harvest_period_report_service.dart';
import '../../panen/services/thermal_printer_service.dart';
import '../utils/number_format.dart';
import '../../../theme/sawitq_theme.dart';

enum _ReportPeriod { thisMonth, thisYear, all, custom }

class RoleProductionReportPage extends StatefulWidget {
  const RoleProductionReportPage({required this.ownerId, super.key});

  final String ownerId;

  @override
  State<RoleProductionReportPage> createState() =>
      _RoleProductionReportPageState();
}

class _RoleProductionReportPageState extends State<RoleProductionReportPage> {
  List<PalmFarm> _farms = const [];
  List<FarmHarvestRecord> _records = const [];
  bool _loading = true;
  String? _errorMessage;
  _ReportPeriod _period = _ReportPeriod.thisMonth;
  DateTime _customStart = DateTime.now();
  DateTime _customEnd = DateTime.now();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });
    try {
      final client = Supabase.instance.client;
      final farms = await FarmRepository(client).fetchForOwner(widget.ownerId);
      final records = await FarmHarvestRepository(
        client,
      ).fetchForFarms(farms.map((farm) => farm.id).toList());
      if (!mounted) return;
      setState(() {
        _farms = farms;
        _records = records;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage = 'Laporan belum dapat dimuat. Coba muat ulang.';
      });
      debugPrint('Load organization production report failed: $error');
    }
  }

  DateTime get _periodStart {
    final now = DateTime.now();
    switch (_period) {
      case _ReportPeriod.thisMonth:
        return DateTime(now.year, now.month, 1);
      case _ReportPeriod.thisYear:
        return DateTime(now.year, 1, 1);
      case _ReportPeriod.all:
        return DateTime(2000);
      case _ReportPeriod.custom:
        return DateTime(
          _customStart.year,
          _customStart.month,
          _customStart.day,
        );
    }
  }

  DateTime get _periodEnd {
    final now = DateTime.now();
    switch (_period) {
      case _ReportPeriod.thisMonth:
      case _ReportPeriod.thisYear:
        return DateTime(now.year, now.month, now.day, 23, 59, 59);
      case _ReportPeriod.all:
        return DateTime(2100);
      case _ReportPeriod.custom:
        return DateTime(
          _customEnd.year,
          _customEnd.month,
          _customEnd.day,
          23,
          59,
          59,
        );
    }
  }

  List<FarmHarvestRecord> get _periodRecords => _records.where((record) {
    return !record.periodStartDate.isAfter(_periodEnd) &&
        !record.periodEndDate.isBefore(_periodStart);
  }).toList();

  String get _periodLabel {
    final now = DateTime.now();
    switch (_period) {
      case _ReportPeriod.thisMonth:
        return 'Bulan ${_monthName(now.month)} ${now.year}';
      case _ReportPeriod.thisYear:
        return 'Tahun ${now.year}';
      case _ReportPeriod.all:
        return 'Semua periode';
      case _ReportPeriod.custom:
        return '${_dateLabel(_customStart)} – ${_dateLabel(_customEnd)}';
    }
  }

  Future<void> _selectCustomRange() async {
    final start = await showDatePicker(
      context: context,
      initialDate: _customStart,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: 'Pilih tanggal mulai',
    );
    if (start == null || !mounted) return;
    final end = await showDatePicker(
      context: context,
      initialDate: _customEnd.isBefore(start) ? start : _customEnd,
      firstDate: start,
      lastDate: DateTime(2100),
      helpText: 'Pilih tanggal akhir',
    );
    if (end == null || !mounted) return;
    setState(() {
      _customStart = start;
      _customEnd = end;
      _period = _ReportPeriod.custom;
    });
  }

  Map<String, String> get _farmNames => {
    for (final farm in _farms) farm.id: farm.name,
  };

  Future<List<int>> _buildPdf() => HarvestPeriodReportService.buildPdf(
    periodLabel: _periodLabel,
    records: _periodRecords,
    farmNames: _farmNames,
  );

  Future<void> _printPdf() async {
    try {
      final bytes = await _buildPdf();
      await Printing.layoutPdf(
        onLayout: (_) async => Uint8List.fromList(bytes),
        name: HarvestPeriodReportService.fileName(_periodLabel),
      );
    } catch (error) {
      _showMessage('PDF belum dapat dicetak: $error');
    }
  }

  Future<void> _sharePdf() async {
    try {
      final bytes = await _buildPdf();
      final filename = HarvestPeriodReportService.fileName(_periodLabel);
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              Uint8List.fromList(bytes),
              mimeType: 'application/pdf',
              name: filename,
            ),
          ],
          fileNameOverrides: [filename],
          subject: 'Laporan produksi kelompok $_periodLabel',
          text: 'Laporan produksi SawitQ · $_periodLabel',
          downloadFallbackEnabled: true,
        ),
      );
    } catch (error) {
      _showMessage('Laporan belum dapat dibagikan: $error');
    }
  }

  Future<void> _printThermal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final address = prefs.getString(
        ThermalPrinterSettingsPage.printerAddressKey,
      );
      if (address == null || address.isEmpty) {
        _showMessage('Pilih printer terlebih dahulu di Pengaturan.');
        await _openPrinterSettings();
        return;
      }
      final bytes = await HarvestPeriodReportService.buildThermalReceipt(
        periodLabel: _periodLabel,
        records: _periodRecords,
        farmNames: _farmNames,
        paperWidthMm:
            prefs.getInt(ThermalPrinterSettingsPage.paperWidthKey) ?? 58,
        feedLines: prefs.getInt(ThermalPrinterSettingsPage.feedLinesKey) ?? 3,
        cutPaper: prefs.getBool(ThermalPrinterSettingsPage.cutPaperKey) ?? true,
      );
      await createThermalPrinterService().printBytes(
        address: address,
        bytes: bytes,
      );
      _showMessage('Laporan dikirim ke printer thermal.');
    } catch (error) {
      _showMessage('Cetak thermal gagal: $error');
    }
  }

  Future<void> _openPrinterSettings() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const ThermalPrinterSettingsPage(),
      ),
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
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

  String _dateLabel(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/${date.year}';

  double? _bjrFor(List<FarmHarvestRecord> records) {
    final complete = records
        .where(
          (record) =>
              record.averageBunchWeightKg != null &&
              record.bunchCount != null &&
              record.weightKg != null,
        )
        .toList();
    final bunches = complete.fold<int>(
      0,
      (total, record) => total + (record.bunchCount ?? 0),
    );
    if (bunches == 0) return null;
    final weight = complete.fold<double>(
      0,
      (total, record) => total + (record.weightKg ?? 0),
    );
    return weight / bunches;
  }

  @override
  Widget build(BuildContext context) => Material(
    color: SawitQColors.canvas,
    child: RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          const Text(
            'Laporan kelompok',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 5),
          const Text(
            'Ringkasan produksi dan BJR dari seluruh kebun terdaftar.',
            style: TextStyle(color: SawitQColors.mutedText, fontSize: 13),
          ),
          const SizedBox(height: 18),
          DropdownButtonFormField<_ReportPeriod>(
            initialValue: _period,
            decoration: const InputDecoration(
              labelText: 'Periode laporan',
              prefixIcon: Icon(Icons.date_range_outlined),
            ),
            items: const [
              DropdownMenuItem(
                value: _ReportPeriod.thisMonth,
                child: Text('Bulan ini'),
              ),
              DropdownMenuItem(
                value: _ReportPeriod.thisYear,
                child: Text('Tahun ini'),
              ),
              DropdownMenuItem(
                value: _ReportPeriod.all,
                child: Text('Semua periode'),
              ),
              DropdownMenuItem(
                value: _ReportPeriod.custom,
                child: Text('Pilih tanggal'),
              ),
            ],
            onChanged: (value) {
              if (value == null) return;
              if (value == _ReportPeriod.custom) {
                _selectCustomRange();
              } else {
                setState(() => _period = value);
              }
            },
          ),
          if (_period == _ReportPeriod.custom) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _selectCustomRange,
                icon: const Icon(Icons.edit_calendar_outlined),
                label: Text(_periodLabel),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: _loading ? null : _printPdf,
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: const Text('Cetak PDF'),
              ),
              OutlinedButton.icon(
                onPressed: _loading ? null : _sharePdf,
                icon: const Icon(Icons.share_outlined),
                label: const Text('Bagikan / WhatsApp'),
              ),
              OutlinedButton.icon(
                onPressed: _loading ? null : _printThermal,
                icon: const Icon(Icons.print_outlined),
                label: const Text('Printer thermal'),
              ),
              TextButton.icon(
                onPressed: _openPrinterSettings,
                icon: const Icon(Icons.settings_outlined),
                label: const Text('Pengaturan'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_errorMessage != null)
            _ReportMessage(
              message: _errorMessage!,
              action: TextButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh),
                label: const Text('Coba lagi'),
              ),
            )
          else ...[
            _SummaryCard(
              title: 'Total produksi tercatat',
              value:
                  '${formatThousands(_periodRecords.fold<double>(0, (total, record) => total + (record.weightKg ?? 0)) / 1000, decimals: 2)} ton',
              caption: '$_periodLabel · ${_periodRecords.length} catatan panen',
              icon: Icons.agriculture_outlined,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _SmallMetricCard(
                    label: 'Kebun',
                    value: '${_farms.length}',
                    icon: Icons.park_outlined,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _SmallMetricCard(
                    label: 'Tandan',
                    value: formatThousands(
                      _periodRecords.fold<int>(
                        0,
                        (total, record) => total + (record.bunchCount ?? 0),
                      ),
                    ),
                    icon: Icons.spa_outlined,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _SmallMetricCard(
                    label: 'BJR gabungan',
                    value: _bjrFor(_periodRecords) == null
                        ? '--'
                        : '${formatThousands(_bjrFor(_periodRecords) ?? 0, decimals: 2)} kg',
                    icon: Icons.monitor_weight_outlined,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            const Text(
              'Produksi per kebun',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            if (_farms.isEmpty)
              const _ReportMessage(
                message: 'Belum ada kebun. Tambahkan kebun dari menu Kebun.',
              )
            else
              for (final farm in _farms)
                _FarmProductionCard(
                  farm: farm,
                  records: _periodRecords
                      .where((record) => record.farmId == farm.id)
                      .toList(),
                  bjr: _bjrFor(
                    _periodRecords
                        .where((record) => record.farmId == farm.id)
                        .toList(),
                  ),
                ),
          ],
        ],
      ),
    ),
  );
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.title,
    required this.value,
    required this.caption,
    required this.icon,
  });

  final String title;
  final String value;
  final String caption;
  final IconData icon;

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
        CircleAvatar(
          backgroundColor: Colors.white.withValues(alpha: .14),
          child: Icon(icon, color: Colors.white),
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(color: Color(0xFFDCE9DF), fontSize: 12),
              ),
              const SizedBox(height: 3),
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                caption,
                style: const TextStyle(color: Color(0xFFDCE9DF), fontSize: 11),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _SmallMetricCard extends StatelessWidget {
  const _SmallMetricCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 13),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: SawitQColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: SawitQColors.forest),
        const SizedBox(height: 8),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 10, color: SawitQColors.mutedText),
        ),
      ],
    ),
  );
}

class _FarmProductionCard extends StatelessWidget {
  const _FarmProductionCard({
    required this.farm,
    required this.records,
    required this.bjr,
  });

  final PalmFarm farm;
  final List<FarmHarvestRecord> records;
  final double? bjr;

  @override
  Widget build(BuildContext context) {
    final weight = records.fold<double>(
      0,
      (total, record) => total + (record.weightKg ?? 0),
    );
    final bunches = records.fold<int>(
      0,
      (total, record) => total + (record.bunchCount ?? 0),
    );
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: SawitQColors.border),
      ),
      child: ListTile(
        leading: const CircleAvatar(
          backgroundColor: SawitQColors.paleGreen,
          child: Icon(Icons.park_outlined, color: SawitQColors.forest),
        ),
        title: Text(
          farm.name,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${formatThousands(weight / 1000, decimals: 2)} ton · ${formatThousands(bunches)} tandan · BJR ${bjr == null ? '--' : '${formatThousands(bjr ?? 0, decimals: 2)} kg'}',
          maxLines: 2,
        ),
        trailing: Text('${records.length} catatan'),
      ),
    );
  }
}

class _ReportMessage extends StatelessWidget {
  const _ReportMessage({required this.message, this.action});

  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: SawitQColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [Text(message), if (action != null) action!],
    ),
  );
}
