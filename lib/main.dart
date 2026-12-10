import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_screen.dart';
import 'features/aktivitas/pages/farm_activities_page.dart';
import 'features/auth/models/user_profile.dart';
import 'features/auth/pages/edit_profile_page.dart';
import 'features/auth/services/user_profile_repository.dart';
import 'features/farms/data/farm_repository.dart';
import 'features/farms/models/palm_farm.dart';
import 'features/farms/pages/farm_management_page.dart';
import 'features/panen/data/farm_harvest_repository.dart';
import 'features/panen/models/farm_harvest_record.dart';
import 'features/panen/pages/farm_harvest_page.dart';
import 'features/panen/pages/thermal_printer_settings_page.dart';
import 'features/panen/services/harvest_period_report_service.dart';
import 'features/panen/services/thermal_printer_service.dart';
import 'features/perawatan/data/farm_care_repository.dart';
import 'features/perawatan/models/farm_care_activity.dart';
import 'features/kelompok/pages/kelompok_dashboard_page.dart';
import 'features/kud/pages/kud_dashboard_page.dart';
import 'features/organization_members/pages/organization_member_home_page.dart';
import 'features/marketplace/pages/marketplace_page.dart';
import 'features/marketplace/pages/marketplace_buyer_dashboard_page.dart';
import 'features/pekerja/pages/pekerja_dashboard_page.dart';
import 'features/pricing/pages/owner_price_dashboard_page.dart';
import 'features/pricing/pages/tbs_price_page.dart';
import 'features/shared/utils/number_format.dart';
import 'theme/sawitq_theme.dart';

const _supabaseUrl = String.fromEnvironment(
  'SUPABASE_URL',
  defaultValue: 'https://jecuhocokiecjicevuoo.supabase.co',
);
const _supabasePublishableKey =
    'sb_publishable_sCyVks-Qi4OUTsXNqSPLWg_6fFAz8pR';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (_supabaseUrl.startsWith('https://')) {
    await Supabase.initialize(
      url: _supabaseUrl,
      publishableKey: _supabasePublishableKey,
    );
  }
  runApp(SawitQApp(supabaseConfigured: _supabaseUrl.startsWith('https://')));
}

class SawitQApp extends StatelessWidget {
  const SawitQApp({this.supabaseConfigured = false, super.key});

  final bool supabaseConfigured;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SawitQ',
      debugShowCheckedModeBanner: false,
      theme: SawitQTheme.light,
      home: AuthGate(supabaseConfigured: supabaseConfigured),
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({required this.supabaseConfigured, super.key});

  final bool supabaseConfigured;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  StreamSubscription<AuthState>? _authSubscription;
  Session? _session;
  Future<UserProfile>? _profileFuture;
  bool _demoMode = false;

  @override
  void initState() {
    super.initState();
    if (widget.supabaseConfigured) {
      final auth = Supabase.instance.client.auth;
      _session = auth.currentSession;
      if (_session != null) {
        _profileFuture = _fetchProfile(_session!.user.id);
      }
      _authSubscription = auth.onAuthStateChange.listen((data) {
        if (!mounted) return;
        setState(() {
          _session = data.session;
          _profileFuture = data.session == null
              ? null
              : _fetchProfile(data.session!.user.id);
        });
      });
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_demoMode) {
      return SawitQHome(
        displayName: 'Gede',
        userRole: 'Mode demo',
        onSignOut: () => setState(() => _demoMode = false),
      );
    }
    if (_session != null) {
      return FutureBuilder<UserProfile>(
        future: _profileFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return _profileErrorPage();
          }
          return _homeForProfile(snapshot.data!);
        },
      );
    }
    return AuthScreen(
      supabaseConfigured: widget.supabaseConfigured,
      onDemo: () => setState(() => _demoMode = true),
    );
  }

  Future<UserProfile> _fetchProfile(String userId) =>
      UserProfileRepository(Supabase.instance.client).fetchForUser(userId);

  Widget _homeForProfile(UserProfile profile) {
    final displayName = profile.fullName.trim().split(' ').first;
    final signOut = () => Supabase.instance.client.auth.signOut();
    return switch (profile.role) {
      SawitQRole.petaniMandiri => SawitQHome(
        displayName: displayName,
        userRole: profile.role.label,
        userId: profile.id,
        profile: profile,
        onSignOut: signOut,
      ),
      SawitQRole.kelompok => KelompokDashboardPage(
        profile: profile,
        onSignOut: signOut,
      ),
      SawitQRole.kud => KudDashboardPage(profile: profile, onSignOut: signOut),
      SawitQRole.pekerja => PekerjaDashboardPage(
        profile: profile,
        onSignOut: signOut,
      ),
      SawitQRole.pabrik || SawitQRole.lapak => MarketplaceBuyerDashboardPage(
        profile: profile,
        onSignOut: signOut,
      ),
      SawitQRole.owner => OwnerPriceDashboardPage(
        profile: profile,
        onSignOut: signOut,
      ),
      SawitQRole.anggota => OrganizationMemberHomePage(
        profile: profile,
        onSignOut: signOut,
      ),
    };
  }

  Widget _profileErrorPage() {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.sync_problem_outlined, size: 38),
              const SizedBox(height: 12),
              const Text(
                'Profil belum dapat dimuat',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              const Text(
                'Pastikan migration database SawitQ sudah diterapkan di Supabase.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => setState(() {
                  _profileFuture = _fetchProfile(_session!.user.id);
                }),
                child: const Text('Coba lagi'),
              ),
              TextButton(
                onPressed: () => Supabase.instance.client.auth.signOut(),
                child: const Text('Keluar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SawitQHome extends StatefulWidget {
  const SawitQHome({
    required this.displayName,
    required this.userRole,
    required this.onSignOut,
    this.userId,
    this.profile,
    super.key,
  });

  final String displayName;
  final String userRole;
  final VoidCallback onSignOut;
  final String? userId;
  final UserProfile? profile;

  @override
  State<SawitQHome> createState() => _SawitQHomeState();
}

class _SawitQHomeState extends State<SawitQHome> {
  int _selectedTab = 0;
  double _todayHarvest = 18.6;
  List<PalmFarm> _dashboardFarms = const [];
  List<FarmHarvestRecord> _dashboardHarvestRecords = const [];
  List<FarmCareActivity> _dashboardCareActivities = const [];
  bool _isDashboardLoading = false;
  String? _dashboardError;
  UserProfile? _profile;
  final TextEditingController _harvestController = TextEditingController();
  final TextEditingController _taskController = TextEditingController();
  final List<_Activity> _activities = [
    _Activity(
      'Panen Blok A',
      'Hari ini • 09.42',
      '1.240 kg',
      Icons.agriculture,
    ),
    _Activity('Pemupukan Blok C', 'Hari ini • 08.15', 'Selesai', Icons.grass),
    _Activity(
      'Perawatan jalan',
      'Kemarin • 15.30',
      'Dalam proses',
      Icons.handyman,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _profile = widget.profile;
    _loadDashboardData();
  }

  String get _currentDisplayName {
    final fullName = (_profile?.fullName ?? widget.displayName).trim();
    return fullName.isEmpty ? 'Petani' : fullName.split(' ').first;
  }

  Future<void> _editProfile() async {
    final profile = _profile;
    if (profile == null) return;
    final updated = await Navigator.of(context).push<UserProfile>(
      MaterialPageRoute<UserProfile>(
        builder: (_) => EditProfilePage(profile: profile),
      ),
    );
    if (updated != null && mounted) {
      setState(() => _profile = updated);
    }
  }

  Future<void> _loadDashboardData() async {
    final userId = widget.userId;
    if (userId == null) return;
    setState(() {
      _isDashboardLoading = true;
      _dashboardError = null;
    });
    try {
      final client = Supabase.instance.client;
      final farms = await FarmRepository(client).fetchForOwner(userId);
      final farmIds = farms.map((farm) => farm.id).toList();
      final results = await Future.wait([
        FarmHarvestRepository(client).fetchForFarms(farmIds),
        FarmCareRepository(client).fetchForFarms(farmIds),
      ]);
      if (!mounted) return;
      setState(() {
        _dashboardFarms = farms;
        _dashboardHarvestRecords = results[0] as List<FarmHarvestRecord>;
        _dashboardCareActivities = results[1] as List<FarmCareActivity>;
        _isDashboardLoading = false;
      });
    } catch (error) {
      debugPrint('Load SawitQ dashboard data failed: $error');
      if (!mounted) return;
      setState(() {
        _isDashboardLoading = false;
        _dashboardError = 'Data kebun belum dapat disinkronkan.';
      });
    }
  }

  double get _monthlyHarvestTon {
    if (widget.userId == null) return _todayHarvest;
    return _dashboardHarvestRecords
            .where((record) => _isInCurrentMonth(record.date))
            .fold<double>(
              0,
              (total, record) => total + (record.weightKg ?? 0),
            ) /
        1000;
  }

  int get _monthlyHarvestCount => _dashboardHarvestRecords
      .where((record) => _isInCurrentMonth(record.periodEndDate))
      .length;

  double get _managedAreaHectares => _dashboardFarms.fold<double>(
    0,
    (total, farm) => total + farm.areaHectares,
  );

  double get _monthlyCareCost => _dashboardCareActivities
      .where((activity) => _isInCurrentMonth(activity.date))
      .fold<double>(0, (total, activity) => total + activity.cost);

  bool _isInCurrentMonth(DateTime date) {
    final now = DateTime.now();
    return date.year == now.year && date.month == now.month;
  }

  List<_DashboardPeriod> get _dashboardPeriods {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final monthStart = DateTime(now.year, now.month);
    final previousMonthStart = DateTime(now.year, now.month - 1);
    final quarterStart = DateTime(now.year, now.month - 2);
    final yearStart = DateTime(now.year);
    return [
      _DashboardPeriod(label: 'Bulan ini', start: monthStart, end: today),
      _DashboardPeriod(
        label: 'Bulan lalu',
        start: previousMonthStart,
        end: monthStart.subtract(const Duration(days: 1)),
      ),
      _DashboardPeriod(
        label: '3 bulan terakhir',
        start: quarterStart,
        end: today,
      ),
      _DashboardPeriod(label: 'Tahun ini', start: yearStart, end: today),
      const _DashboardPeriod(label: 'Semua periode'),
    ];
  }

  List<FarmHarvestRecord> _recordsForPeriod(_DashboardPeriod period) =>
      _dashboardHarvestRecords.where(period.includes).toList()..sort(
        (left, right) => right.periodEndDate.compareTo(left.periodEndDate),
      );

  Future<void> _showProductionPeriodPicker() async {
    final selected = await showModalBottomSheet<_DashboardPeriod>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _DashboardPopupSheet(
        title: 'Produksi per periode',
        subtitle: 'Pilih periode untuk melihat catatan panen.',
        icon: Icons.trending_up_rounded,
        child: Column(
          children: [
            for (final period in _dashboardPeriods)
              Builder(
                builder: (context) {
                  final records = _recordsForPeriod(period);
                  final totalKg = records.fold<double>(
                    0,
                    (total, record) => total + (record.weightKg ?? 0),
                  );
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                    leading: const CircleAvatar(
                      backgroundColor: SawitQColors.paleGreen,
                      child: Icon(
                        Icons.calendar_month_rounded,
                        color: SawitQColors.forest,
                      ),
                    ),
                    title: Text(
                      period.label,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${records.length} catatan · ${formatThousands(totalKg / 1000, decimals: 2)} ton',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.pop(sheetContext, period),
                  );
                },
              ),
          ],
        ),
      ),
    );
    if (selected != null && mounted) {
      await _showProductionPeriodDetails(selected);
    }
  }

  Future<void> _showProductionPeriodDetails(_DashboardPeriod period) async {
    final records = _recordsForPeriod(period);
    final totalKg = records.fold<double>(
      0,
      (total, record) => total + (record.weightKg ?? 0),
    );
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _DashboardPopupSheet(
        title: period.label,
        subtitle:
            'Total ${formatThousands(totalKg, decimals: 1)} kg · ${records.length} catatan panen',
        icon: Icons.agriculture_outlined,
        child: Column(
          children: [
            _ProductionReportActions(
              onPdf: () => _printProductionPdf(period, records),
              onShare: () => _shareProductionPdf(period, records),
              onThermal: () => _printProductionThermal(period, records),
              onPrinterSettings: _openThermalPrinterSettings,
            ),
            if (records.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(
                  child: Text('Belum ada catatan panen di periode ini.'),
                ),
              )
            else ...[
              for (final record in records)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                  leading: const CircleAvatar(
                    backgroundColor: SawitQColors.orangeSoft,
                    child: Icon(
                      Icons.scale_outlined,
                      color: SawitQColors.orangeDark,
                    ),
                  ),
                  title: Text(
                    _dashboardFarms
                            .where((farm) => farm.id == record.farmId)
                            .firstOrNull
                            ?.name ??
                        record.method.label,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${record.method.label} · ${_formatHarvestPeriod(record.periodStartDate, record.periodEndDate)}${record.tphName == null ? '' : ' · TPH ${record.tphName}'}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Text(
                    record.weightKg == null
                        ? '${formatThousands(record.bunchCount ?? 0)} tandan'
                        : '${formatThousands(record.weightKg!, decimals: 1)} kg${record.bunchCount == null ? '' : '\n${formatThousands(record.bunchCount!)} tandan'}${record.averageBunchWeightKg == null ? '' : '\nBJR ${formatThousands(record.averageBunchWeightKg!, decimals: 2)} kg'}',
                    style: const TextStyle(
                      color: SawitQColors.forest,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  onTap: () {
                    final farm = _dashboardFarms
                        .where((item) => item.id == record.farmId)
                        .firstOrNull;
                    Navigator.pop(sheetContext);
                    if (farm != null) {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => FarmHarvestPage(farm: farm),
                        ),
                      );
                    }
                  },
                ),
            ],
          ],
        ),
      ),
    );
  }

  Map<String, String> get _harvestFarmNames => {
    for (final farm in _dashboardFarms) farm.id: farm.name,
  };

  Future<List<int>> _productionPdfBytes(
    _DashboardPeriod period,
    List<FarmHarvestRecord> records,
  ) => HarvestPeriodReportService.buildPdf(
    periodLabel: period.label,
    records: records,
    farmNames: _harvestFarmNames,
  );

  Future<void> _printProductionPdf(
    _DashboardPeriod period,
    List<FarmHarvestRecord> records,
  ) async {
    try {
      final bytes = await _productionPdfBytes(period, records);
      await Printing.layoutPdf(
        onLayout: (_) async => Uint8List.fromList(bytes),
        name: HarvestPeriodReportService.fileName(period.label),
      );
    } catch (error) {
      _showReportMessage('PDF belum dapat dicetak: $error');
    }
  }

  Future<void> _shareProductionPdf(
    _DashboardPeriod period,
    List<FarmHarvestRecord> records,
  ) async {
    try {
      final bytes = await _productionPdfBytes(period, records);
      final filename = HarvestPeriodReportService.fileName(period.label);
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
          subject: 'Laporan timbang produksi ${period.label}',
          text: 'Laporan timbang produksi SawitQ · ${period.label}',
          downloadFallbackEnabled: true,
        ),
      );
    } catch (error) {
      _showReportMessage('Laporan belum dapat dibagikan: $error');
    }
  }

  Future<void> _printProductionThermal(
    _DashboardPeriod period,
    List<FarmHarvestRecord> records,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final address = prefs.getString(
        ThermalPrinterSettingsPage.printerAddressKey,
      );
      if (address == null || address.isEmpty) {
        _showReportMessage(
          'Pilih printer terlebih dahulu di pengaturan printer.',
        );
        await _openThermalPrinterSettings();
        return;
      }
      final bytes = await HarvestPeriodReportService.buildThermalReceipt(
        periodLabel: period.label,
        records: records,
        farmNames: _harvestFarmNames,
        paperWidthMm:
            prefs.getInt(ThermalPrinterSettingsPage.paperWidthKey) ?? 58,
        feedLines: prefs.getInt(ThermalPrinterSettingsPage.feedLinesKey) ?? 3,
        cutPaper: prefs.getBool(ThermalPrinterSettingsPage.cutPaperKey) ?? true,
      );
      await createThermalPrinterService().printBytes(
        address: address,
        bytes: bytes,
      );
      _showReportMessage('Laporan dikirim ke printer.');
    } catch (error) {
      _showReportMessage('Cetak thermal gagal: $error');
    }
  }

  Future<void> _openThermalPrinterSettings() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const ThermalPrinterSettingsPage(),
      ),
    );
  }

  void _showReportMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _showFarmAreaDetails() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _DashboardPopupSheet(
        title: 'Luas terkelola',
        subtitle:
            '${_dashboardFarms.length} kebun · ${_managedAreaHectares.toStringAsFixed(1)} ha total',
        icon: Icons.park_outlined,
        child: _dashboardFarms.isEmpty
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: Text('Belum ada kebun terdaftar.')),
              )
            : Column(
                children: [
                  for (final farm in _dashboardFarms)
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                      leading: const CircleAvatar(
                        backgroundColor: SawitQColors.paleGreen,
                        child: Icon(
                          Icons.landscape_outlined,
                          color: SawitQColors.forest,
                        ),
                      ),
                      title: Text(
                        farm.name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text('${farm.totalPalms} pokok terdata'),
                      trailing: Text(
                        '${farm.areaHectares.toStringAsFixed(1)} ha',
                        style: const TextStyle(
                          color: SawitQColors.forest,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      onTap: () {
                        Navigator.pop(sheetContext);
                        setState(() => _selectedTab = 1);
                      },
                    ),
                ],
              ),
      ),
    );
  }

  String _formatHarvestPeriod(DateTime start, DateTime end) {
    String format(DateTime date) =>
        '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year}';
    return start.year == end.year &&
            start.month == end.month &&
            start.day == end.day
        ? format(start)
        : '${format(start)}–${format(end)}';
  }

  void _openMarketplace() {
    final profile = _profile;
    if (profile == null) {
      _showMessage('Masuk dengan akun untuk membuka Pasar SawitQ.');
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MarketplacePage(profile: profile),
      ),
    );
  }

  String _formatCompactRupiah(double amount) {
    if (amount >= 1000000) {
      return 'Rp ${(amount / 1000000).toStringAsFixed(1)} jt';
    }
    if (amount >= 1000) {
      return 'Rp ${(amount / 1000).toStringAsFixed(1)} rb';
    }
    return 'Rp ${amount.toStringAsFixed(0)}';
  }

  @override
  void dispose() {
    _harvestController.dispose();
    _taskController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: IndexedStack(
              index: _selectedTab,
              children: [
                _buildDashboard(),
                _buildBlocks(),
                _buildActivities(),
                _buildReports(),
                if (_selectedTab == 4)
                  const ThermalPrinterSettingsPage()
                else
                  const SizedBox.shrink(),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedTab,
        onDestinationSelected: _selectTab,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.space_dashboard_outlined),
            selectedIcon: Icon(Icons.space_dashboard),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map),
            label: 'Kebun',
          ),
          NavigationDestination(
            icon: Icon(Icons.checklist_outlined),
            selectedIcon: Icon(Icons.checklist),
            label: 'Aktivitas',
          ),
          NavigationDestination(
            icon: Icon(Icons.insert_chart_outlined),
            selectedIcon: Icon(Icons.insert_chart),
            label: 'Laporan',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Pengaturan',
          ),
        ],
      ),
    );
  }

  void _selectTab(int index) {
    setState(() => _selectedTab = index);
    if (index == 0) _loadDashboardData();
  }

  Widget _buildDashboard() {
    final productionValue = widget.userId == null
        ? '${_todayHarvest.toStringAsFixed(1)} ton'
        : _isDashboardLoading
        ? 'Memuat...'
        : _dashboardError != null
        ? '—'
        : '${_monthlyHarvestTon.toStringAsFixed(1)} ton';
    final productionNote = widget.userId == null
        ? '+12,8%'
        : _isDashboardLoading
        ? 'Sinkronisasi data'
        : _dashboardError != null
        ? _dashboardError!
        : '$_monthlyHarvestCount catatan panen';
    final areaValue = widget.userId == null
        ? '42,8 ha'
        : _isDashboardLoading
        ? 'Memuat...'
        : _dashboardError != null
        ? '—'
        : '${_managedAreaHectares.toStringAsFixed(1)} ha';
    final areaNote = widget.userId == null
        ? '6 blok aktif'
        : _isDashboardLoading
        ? 'Sinkronisasi data'
        : _dashboardError != null
        ? 'Data belum tersedia'
        : '${_dashboardFarms.length} kebun terdaftar';
    return _pageScroll(
      children: [
        _topBar(),
        const SizedBox(height: 22),
        Text(
          'Selamat pagi, $_currentDisplayName 👋',
          style: TextStyle(
            fontSize: 23,
            fontWeight: FontWeight.w800,
            color: Color(0xFF1D2B23),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          'Pantau kebunmu, semua dalam satu tempat.',
          style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
        ),
        const SizedBox(height: 20),
        _farmCard(),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: _iconOnlyMenuCard(
                icon: Icons.storefront_rounded,
                label: 'Pasar Sawit',
                hint: 'Jual hasil kebun dan beli kebutuhan tani',
                background: SawitQColors.paleGreen,
                iconColors: const [SawitQColors.forest, SawitQColors.leaf],
                onTap: _openMarketplace,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: _iconOnlyMenuCard(
                icon: Icons.price_change_rounded,
                label: 'Harga TBS',
                hint: 'Bandingkan harga Pabrik, Lapak, dan DISBUN',
                background: SawitQColors.orangeSoft,
                iconColors: const [
                  SawitQColors.orangeDark,
                  SawitQColors.orange,
                ],
                onTap: _openTbsPrices,
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: _metricCard(
                'Produksi bulan ini',
                productionValue,
                productionNote,
                Icons.trending_up,
                const Color(0xFFE6F3E9),
                onTap: _showProductionPeriodPicker,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _metricCard(
                'Luas terkelola',
                areaValue,
                areaNote,
                Icons.park_outlined,
                SawitQColors.orangeSoft,
                onTap: _showFarmAreaDetails,
              ),
            ),
          ],
        ),
        const SizedBox(height: 23),
        _sectionHeading('Aksi cepat', trailing: 'Kelola'),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _quickAction(
                'Panen TBS',
                Icons.add_circle_outline,
                const Color(0xFF174B35),
                widget.userId == null
                    ? _showHarvestDialog
                    : () => setState(() => _selectedTab = 2),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _quickAction(
                'Perawatan Kebun',
                Icons.add_task,
                const Color(0xFF386B51),
                widget.userId == null
                    ? _showTaskDialog
                    : () => setState(() => _selectedTab = 2),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _quickAction(
                'Lihat blok',
                Icons.grid_view_rounded,
                SawitQColors.orange,
                () => setState(() => _selectedTab = 1),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        _sectionHeading(
          'Aktivitas terbaru',
          trailing: 'Lihat semua',
          onTap: () => setState(() => _selectedTab = 2),
        ),
        const SizedBox(height: 8),
        if (widget.userId == null)
          ..._activities.take(3).map(_activityTile)
        else
          _activityOverviewLink(),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _iconOnlyMenuCard({
    required IconData icon,
    required String label,
    required String hint,
    required Color background,
    required List<Color> iconColors,
    required VoidCallback onTap,
  }) => Tooltip(
    message: '$label — $hint',
    child: Semantics(
      button: true,
      label: label,
      hint: hint,
      child: Container(
        height: 124,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: SawitQColors.border.withValues(alpha: .7)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x101A3424),
              blurRadius: 14,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(24),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(24),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: iconColors,
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(19),
                      boxShadow: [
                        BoxShadow(
                          color: iconColors.first.withValues(alpha: .28),
                          blurRadius: 15,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Icon(icon, color: Colors.white, size: 29),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: SawitQColors.text,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  void _openTbsPrices() {
    final profile = _profile;
    if (profile == null) {
      _showMessage('Masuk dengan akun untuk melihat harga TBS.');
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => TbsPricePage(profile: profile)),
    );
  }

  Widget _topBar() {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFF174B35),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.eco_rounded, color: Colors.white, size: 25),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'SawitQ',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.4,
                ),
              ),
              Text(
                widget.userRole.toUpperCase(),
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  letterSpacing: .7,
                  color: Color(0xFF718078),
                ),
              ),
            ],
          ),
          const Spacer(),
          IconButton.filledTonal(
            onPressed: () => _showMessage(
              'Notifikasi akan tersedia setelah akun terhubung.',
            ),
            icon: const Icon(Icons.notifications_none_rounded),
            style: IconButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFF31473A),
            ),
          ),
          const SizedBox(width: 4),
          Tooltip(
            message: 'Edit profil',
            child: InkWell(
              onTap: _editProfile,
              customBorder: const CircleBorder(),
              child: CircleAvatar(
                radius: 19,
                backgroundColor: const Color(0xFFDCE9DF),
                child: Text(
                  _currentDisplayName.substring(0, 1).toUpperCase(),
                  style: const TextStyle(
                    color: Color(0xFF174B35),
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Keluar',
            onPressed: widget.onSignOut,
            icon: const Icon(Icons.logout_rounded),
            color: const Color(0xFF52655A),
          ),
        ],
      ),
    );
  }

  Widget _farmCard() {
    if (widget.userId != null) return _connectedFarmCard();
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF174B35), Color(0xFF286344)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF174B35).withValues(alpha: .16),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.location_on_outlined,
                size: 16,
                color: Color(0xFFC9E1CE),
              ),
              const SizedBox(width: 4),
              const Text(
                'KEBUN SAYA',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                  color: Color(0xFFC9E1CE),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.wb_sunny_outlined,
                      size: 13,
                      color: SawitQColors.orange,
                    ),
                    SizedBox(width: 5),
                    Text(
                      'Cerah',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Kebun Sumber Rezeki',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Kecamatan Kintamani, Bali',
            style: TextStyle(fontSize: 12, color: Color(0xFFD4E5D8)),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              const Icon(
                Icons.calendar_today_outlined,
                size: 14,
                color: Color(0xFFD4E5D8),
              ),
              const SizedBox(width: 7),
              const Text(
                'Target panen bulan ini',
                style: TextStyle(fontSize: 12, color: Color(0xFFD4E5D8)),
              ),
              const Spacer(),
              Text(
                '${(_todayHarvest / 24 * 100).clamp(0, 100).toStringAsFixed(0)}%',
                style: const TextStyle(
                  fontSize: 13,
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: (_todayHarvest / 24).clamp(0, 1),
              minHeight: 8,
              backgroundColor: Colors.white.withValues(alpha: .19),
              color: SawitQColors.orange,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            '${_todayHarvest.toStringAsFixed(1)} ton dari target 24 ton',
            style: const TextStyle(fontSize: 11, color: Color(0xFFD4E5D8)),
          ),
        ],
      ),
    );
  }

  Widget _connectedFarmCard() {
    final primaryFarm = _dashboardFarms.isEmpty ? null : _dashboardFarms.first;
    final preferredFarmName = _profile?.preferredFarmName.trim() ?? '';
    final isLoading = _isDashboardLoading && _dashboardFarms.isEmpty;
    final totalPalms = _dashboardFarms.fold<int>(
      0,
      (total, farm) => total + farm.totalPalms,
    );
    final profileNameMissing = preferredFarmName.isEmpty && primaryFarm != null;

    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF123F2D), Color(0xFF286C49)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
            ),
          ),
          Positioned(
            top: -66,
            right: -34,
            child: Container(
              width: 190,
              height: 190,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: .055),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(19),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .13),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: const Icon(
                        Icons.forest_rounded,
                        color: Color(0xFFE0F0E4),
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'KEBUN PILIHAN',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.1,
                              color: Color(0xFFD1E6D6),
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Nama tampilan dari profil',
                            style: TextStyle(
                              fontSize: 10,
                              color: Color(0xFFB8D4C0),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .13),
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: .12),
                        ),
                      ),
                      child: Text(
                        _isDashboardLoading
                            ? 'Memuat'
                            : '${_dashboardFarms.length} kebun',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 17),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(
                        isLoading
                            ? 'Memuat kebun...'
                            : preferredFarmName.isNotEmpty
                            ? preferredFarmName
                            : primaryFarm == null
                            ? 'Belum ada kebun'
                            : 'Nama kebun belum diatur',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 21,
                          height: 1.1,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -.3,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton.icon(
                      onPressed: _editProfile,
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                        backgroundColor: Colors.white.withValues(alpha: .12),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 9,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                      icon: const Icon(Icons.edit_outlined, size: 15),
                      label: Text(
                        profileNameMissing ? 'Atur nama' : 'Edit profil',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  primaryFarm == null
                      ? (_dashboardError ?? 'Tambahkan kebun dari menu Kebun.')
                      : preferredFarmName.isEmpty
                      ? 'Isi nama pilihanmu di profil. Data kebun: ${primaryFarm.name}'
                      : 'Data kebun: ${primaryFarm.name} • ${primaryFarm.address}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    height: 1.4,
                    color: Color(0xFFD1E6D6),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _farmSummaryPill(
                        Icons.landscape_outlined,
                        '${_managedAreaHectares.toStringAsFixed(1)} ha',
                        'Total luas',
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: _farmSummaryPill(
                        Icons.spa_outlined,
                        '$totalPalms pokok',
                        'Terdata',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Icon(
                      Icons.agriculture_outlined,
                      size: 15,
                      color: Color(0xFFFFC078),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        _dashboardError != null
                            ? _dashboardError!
                            : 'Panen bulan ini  •  ${_monthlyHarvestTon.toStringAsFixed(1)} ton',
                        style: const TextStyle(
                          color: Color(0xFFF0F5F1),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (_dashboardFarms.isEmpty && !_isDashboardLoading)
                      TextButton(
                        onPressed: () => setState(() => _selectedTab = 1),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                        ),
                        child: const Text('Tambah kebun'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _farmSummaryPill(IconData icon, String value, String label) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .10),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: Colors.white.withValues(alpha: .09)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: const Color(0xFFD1E6D6)),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    style: const TextStyle(
                      color: Color(0xFFB8D4C0),
                      fontSize: 9,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _metricCard(
    String title,
    String value,
    String note,
    IconData icon,
    Color tint, {
    VoidCallback? onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFEBEFEB)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: tint,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(icon, size: 18, color: const Color(0xFF315D40)),
                  ),
                  const Spacer(),
                  Icon(
                    onTap == null
                        ? Icons.more_horiz
                        : Icons.chevron_right_rounded,
                    color: Colors.grey.shade400,
                    size: 20,
                  ),
                ],
              ),
              const SizedBox(height: 15),
              Text(
                title,
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.grey.shade600,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1D2B23),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                note,
                style: const TextStyle(
                  fontSize: 10,
                  color: Color(0xFF578665),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _quickAction(
    String title,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(17),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 5),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: const Color(0xFFEBEFEB)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 23),
            const SizedBox(height: 7),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: Color(0xFF3B4A40),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeading(
    String title, {
    String? trailing,
    VoidCallback? onTap,
  }) {
    return Row(
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: Color(0xFF24352A),
          ),
        ),
        const Spacer(),
        if (trailing != null)
          InkWell(
            onTap: onTap,
            child: Text(
              trailing,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Color(0xFF528061),
              ),
            ),
          ),
      ],
    );
  }

  Widget _activityTile(_Activity activity) {
    final isDone = activity.status == 'Selesai';
    return Container(
      margin: const EdgeInsets.only(top: 7),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEBEFEB)),
      ),
      child: Row(
        children: [
          Container(
            width: 39,
            height: 39,
            decoration: BoxDecoration(
              color: const Color(0xFFEAF2EB),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              activity.icon,
              color: const Color(0xFF376A49),
              size: 19,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  activity.title,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF26362B),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  activity.time,
                  style: TextStyle(fontSize: 10, color: Colors.grey.shade500),
                ),
              ],
            ),
          ),
          Text(
            activity.status,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: isDone ? const Color(0xFF528061) : SawitQColors.orangeDark,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBlocks() {
    final userId = widget.userId;
    if (userId != null) {
      return FarmManagementContent(ownerId: userId, roleLabel: widget.userRole);
    }
    return _buildDemoBlocks();
  }

  Widget _buildDemoBlocks() {
    const blocks = [
      ('Blok A', '8,5 ha', 'Siap panen', 'Tanam 2018', 0.82),
      ('Blok B', '7,2 ha', 'Perlu pemupukan', 'Tanam 2019', 0.56),
      ('Blok C', '9,8 ha', 'Dalam perawatan', 'Tanam 2017', 0.68),
      ('Blok D', '6,3 ha', 'Siap panen', 'Tanam 2020', 0.74),
      ('Blok E', '5,0 ha', 'Siap panen', 'Tanam 2021', 0.48),
      ('Blok F', '6,0 ha', 'Perlu inspeksi', 'Tanam 2019', 0.62),
    ];
    return _pageScroll(
      children: [
        _pageTitle('Data kebun', 'Kelola blok dan kondisi lahanmu.'),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF174B35),
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Row(
            children: [
              Icon(Icons.map_outlined, color: Colors.white, size: 28),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '42,8 hektare',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '6 blok terdaftar • Kintamani',
                      style: TextStyle(color: Color(0xFFD4E5D8), fontSize: 11),
                    ),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_ios, color: Colors.white70, size: 15),
            ],
          ),
        ),
        const SizedBox(height: 20),
        _sectionHeading('Semua blok', trailing: 'Filter'),
        const SizedBox(height: 8),
        ...blocks.map(
          (block) =>
              _blockCard(block.$1, block.$2, block.$3, block.$4, block.$5),
        ),
      ],
    );
  }

  Widget _blockCard(
    String name,
    String area,
    String status,
    String age,
    double health,
  ) {
    final needsAttention = status.contains('Perlu');
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFEBEFEB)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF2EB),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.grid_view_rounded,
                  color: Color(0xFF376A49),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '$area • $age',
                      style: TextStyle(
                        fontSize: 10,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                decoration: BoxDecoration(
                  color: needsAttention
                      ? const Color(0xFFFFF2DB)
                      : const Color(0xFFEAF4EC),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  status,
                  style: TextStyle(
                    fontSize: 9,
                    color: needsAttention
                        ? const Color(0xFF8A6423)
                        : const Color(0xFF447352),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Text(
                'Indeks kondisi',
                style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
              ),
              const Spacer(),
              Text(
                '${(health * 100).toInt()}%',
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: health,
              minHeight: 5,
              backgroundColor: const Color(0xFFEDF0ED),
              color: const Color(0xFF5A8D65),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActivities() {
    final userId = widget.userId;
    if (userId != null) {
      return FarmActivitiesPage(ownerId: userId, roleLabel: widget.userRole);
    }
    return _pageScroll(
      children: [
        _pageTitle('Aktivitas', 'Catatan pekerjaan dan hasil panen.'),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: _quickAction(
                'Panen TBS',
                Icons.add_circle_outline,
                const Color(0xFF174B35),
                _showHarvestDialog,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _quickAction(
                'Perawatan Kebun',
                Icons.add_task,
                const Color(0xFF386B51),
                _showTaskDialog,
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        _sectionHeading('Hari ini', trailing: '${_activities.length} catatan'),
        const SizedBox(height: 6),
        ..._activities.map(_activityTile),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
          ),
          child: const Row(
            children: [
              Icon(Icons.info_outline, color: Color(0xFF528061)),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Catatan tersimpan di perangkat pada prototipe ini. Sinkronisasi akun dapat ditambahkan pada tahap backend.',
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.5,
                    color: Color(0xFF58655D),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _activityOverviewLink() => Card(
    child: ListTile(
      onTap: () => setState(() => _selectedTab = 2),
      leading: const CircleAvatar(
        backgroundColor: SawitQColors.paleGreen,
        child: Icon(Icons.checklist_outlined, color: SawitQColors.forest),
      ),
      title: const Text(
        'Lihat riwayat aktivitas kebun',
        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
      ),
      subtitle: const Text(
        'Panen dan perawatan tersimpan berdasarkan kebun.',
        style: TextStyle(fontSize: 11),
      ),
      trailing: const Icon(Icons.chevron_right_rounded),
    ),
  );

  Widget _buildReports() {
    final isDemo = widget.userId == null;
    final productionTon = _monthlyHarvestTon;
    final monthlyGoal = isDemo ? (productionTon / 24).clamp(0.0, 1.0) : 0.0;
    final productivity = _managedAreaHectares == 0
        ? 0.0
        : productionTon / _managedAreaHectares;
    return _pageScroll(
      children: [
        _pageTitle('Ringkasan laporan', 'Performa operasional kebunmu.'),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFEBEFEB)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'PRODUKSI BULAN INI',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                  color: Color(0xFF718078),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    productionTon.toStringAsFixed(1),
                    style: const TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF1D2B23),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(bottom: 5, left: 5),
                    child: Text(
                      'ton',
                      style: TextStyle(fontSize: 14, color: Color(0xFF718078)),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    isDemo ? 'Target 24 ton' : '$_monthlyHarvestCount catatan',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF528061),
                    ),
                  ),
                ],
              ),
              if (isDemo) ...[
                const SizedBox(height: 13),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: monthlyGoal,
                    minHeight: 8,
                    color: const Color(0xFF4F865D),
                    backgroundColor: const Color(0xFFE8EFE9),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${(monthlyGoal * 100).toStringAsFixed(0)}% target tercapai',
                  style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
                ),
              ] else ...[
                const SizedBox(height: 8),
                Text(
                  'Akumulasi berat panen tercatat bulan ini.',
                  style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _metricCard(
                isDemo ? 'Biaya operasional' : 'Biaya perawatan',
                isDemo ? 'Rp 8,4 jt' : _formatCompactRupiah(_monthlyCareCost),
                isDemo ? 'Bulan berjalan' : 'Bulan ini',
                Icons.payments_outlined,
                SawitQColors.orangeSoft,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _metricCard(
                'Produktivitas',
                isDemo ? '0,43 ton' : '${productivity.toStringAsFixed(2)} ton',
                'per hektare',
                Icons.show_chart,
                SawitQColors.orange,
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        _sectionHeading('Produksi mingguan', trailing: '7 hari terakhir'),
        const SizedBox(height: 16),
        _weeklyChart(),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: SawitQColors.orangeSoft,
            borderRadius: BorderRadius.circular(17),
          ),
          child: const Row(
            children: [
              Icon(Icons.lightbulb_outline, color: SawitQColors.orangeDark),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Lengkapi catatan panen dan biaya agar laporan usaha semakin akurat.',
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.4,
                    color: SawitQColors.orangeDark,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _weeklyChart() {
    const demoValues = [0.42, 0.72, 0.54, 0.88, 0.65, 1.0, 0.76];
    const demoDays = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
    final today = DateTime.now();
    final weekDates = List.generate(
      7,
      (index) => DateTime(today.year, today.month, today.day - 6 + index),
    );
    final weekTotals = weekDates
        .map(
          (day) => _dashboardHarvestRecords
              .where(
                (record) =>
                    record.date.year == day.year &&
                    record.date.month == day.month &&
                    record.date.day == day.day,
              )
              .fold<double>(
                0,
                (total, record) => total + (record.weightKg ?? 0),
              ),
        )
        .toList();
    final maxWeekTotal = weekTotals.fold<double>(
      0,
      (maximum, value) => value > maximum ? value : maximum,
    );
    final values = widget.userId == null
        ? demoValues
        : weekTotals
              .map((value) => maxWeekTotal == 0 ? 0.03 : value / maxWeekTotal)
              .toList();
    const weekdayLabels = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
    final days = widget.userId == null
        ? demoDays
        : weekDates.map((date) => weekdayLabels[date.weekday - 1]).toList();
    final highlightedIndex = widget.userId == null ? 5 : 6;
    return Container(
      padding: const EdgeInsets.fromLTRB(17, 18, 17, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFEBEFEB)),
      ),
      child: SizedBox(
        height: 138,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: List.generate(
            values.length,
            (index) => Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: FractionallySizedBox(
                          heightFactor: values[index],
                          child: Container(
                            decoration: BoxDecoration(
                              color: index == highlightedIndex
                                  ? const Color(0xFF174B35)
                                  : const Color(0xFFB8D2BE),
                              borderRadius: BorderRadius.circular(7),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      days[index],
                      style: TextStyle(
                        fontSize: 9,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pageTitle(String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.w800,
              color: Color(0xFF1D2B23),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            subtitle,
            style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
          ),
        ],
      ),
    );
  }

  Widget _pageScroll({required List<Widget> children}) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Future<void> _showHarvestDialog() async {
    final controller = _harvestController;
    final amount = await showModalBottomSheet<double>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Container(
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 28),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sheetHandle(),
                const SizedBox(height: 20),
                const Text(
                  'Catat hasil panen',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 5),
                Text(
                  'Masukkan total berat panen hari ini.',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: controller,
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Berat panen (kg)',
                    hintText: 'Contoh: 1240',
                    suffixText: 'kg',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      final value = double.tryParse(
                        controller.text.replaceAll(',', '.'),
                      );
                      if (value != null && value > 0)
                        Navigator.pop(context, value);
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF174B35),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: const Text('Simpan catatan'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (amount == null || !mounted) return;
    setState(() {
      _todayHarvest += amount / 1000;
      _activities.insert(
        0,
        _Activity(
          'Panen baru',
          'Baru saja',
          '${amount.toStringAsFixed(0)} kg',
          Icons.agriculture,
        ),
      );
    });
    _showMessage('Catatan panen berhasil ditambahkan.');
  }

  Future<void> _showTaskDialog() async {
    final controller = _taskController;
    final task = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Container(
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 28),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sheetHandle(),
                const SizedBox(height: 20),
                const Text(
                  'Tambah aktivitas',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 5),
                Text(
                  'Tulis pekerjaan yang perlu dicatat.',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: controller,
                  autofocus: true,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: 'Nama aktivitas',
                    hintText: 'Contoh: Pemupukan Blok B',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      final value = controller.text.trim();
                      if (value.isNotEmpty) Navigator.pop(context, value);
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF174B35),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: const Text('Simpan aktivitas'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (task == null || !mounted) return;
    setState(
      () => _activities.insert(
        0,
        _Activity(task, 'Baru saja', 'Direncanakan', Icons.task_alt),
      ),
    );
    _showMessage('Aktivitas berhasil ditambahkan.');
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Widget _sheetHandle() {
    return Center(
      child: Container(
        width: 38,
        height: 4,
        decoration: BoxDecoration(
          color: const Color(0xFFD9DFDA),
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );
  }
}

class _ProductionReportActions extends StatelessWidget {
  const _ProductionReportActions({
    required this.onPdf,
    required this.onShare,
    required this.onThermal,
    required this.onPrinterSettings,
  });

  final VoidCallback onPdf;
  final VoidCallback onShare;
  final VoidCallback onThermal;
  final VoidCallback onPrinterSettings;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      children: [
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: onPdf,
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: const Text('Cetak PDF'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: onShare,
                icon: const Icon(Icons.share_outlined),
                label: const Text('Bagikan PDF'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: onThermal,
                icon: const Icon(Icons.receipt_long_outlined),
                label: const Text('Cetak thermal'),
              ),
            ),
            IconButton(
              onPressed: onPrinterSettings,
              tooltip: 'Pengaturan printer',
              icon: const Icon(Icons.settings_outlined),
            ),
          ],
        ),
      ],
    ),
  );
}

class _DashboardPeriod {
  const _DashboardPeriod({required this.label, this.start, this.end});

  final String label;
  final DateTime? start;
  final DateTime? end;

  bool includes(FarmHarvestRecord record) {
    final date = record.periodEndDate;
    if (start != null && date.isBefore(start!)) return false;
    if (end != null && date.isAfter(end!)) return false;
    return true;
  }
}

class _DashboardPopupSheet extends StatelessWidget {
  const _DashboardPopupSheet({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.child,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.82,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: const Color(0xFFDCE3DD),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 20, 18, 14),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: SawitQColors.paleGreen,
                  child: Icon(icon, color: SawitQColors.forest),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: SawitQColors.text,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          color: SawitQColors.mutedText,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                  tooltip: 'Tutup',
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: child,
            ),
          ),
        ],
      ),
    ),
  );
}

class _Activity {
  const _Activity(this.title, this.time, this.status, this.icon);
  final String title;
  final String time;
  final String status;
  final IconData icon;
}
