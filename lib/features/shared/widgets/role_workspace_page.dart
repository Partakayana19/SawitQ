import 'package:flutter/material.dart';

import '../../auth/models/user_profile.dart';
import '../../auth/pages/edit_profile_page.dart';
import '../../aktivitas/pages/farm_activities_page.dart';
import '../../panen/pages/thermal_printer_settings_page.dart';
import '../pages/role_production_report_page.dart';
import '../../../theme/sawitq_theme.dart';

class RoleShortcut {
  const RoleShortcut(this.title, this.subtitle, this.icon, {this.onTap});

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback? onTap;
}

class RoleWorkspacePage extends StatefulWidget {
  const RoleWorkspacePage({
    required this.profile,
    required this.title,
    required this.description,
    required this.shortcuts,
    required this.onSignOut,
    this.includeFarmWorkspace = false,
    super.key,
  });

  final UserProfile profile;
  final String title;
  final String description;
  final List<RoleShortcut> shortcuts;
  final VoidCallback onSignOut;
  final bool includeFarmWorkspace;

  @override
  State<RoleWorkspacePage> createState() => _RoleWorkspacePageState();
}

class _RoleWorkspacePageState extends State<RoleWorkspacePage> {
  late UserProfile _profile;
  int _selectedTab = 0;

  @override
  void initState() {
    super.initState();
    _profile = widget.profile;
  }

  @override
  void didUpdateWidget(covariant RoleWorkspacePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile != widget.profile) _profile = widget.profile;
  }

  Future<void> _editProfile() async {
    final updated = await Navigator.of(context).push<UserProfile>(
      MaterialPageRoute<UserProfile>(
        builder: (_) => EditProfilePage(profile: _profile),
      ),
    );
    if (updated != null && mounted) setState(() => _profile = updated);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SawitQColors.canvas,
      appBar: AppBar(
        backgroundColor: SawitQColors.canvas,
        title: const Text(
          'SawitQ',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Edit profil',
            onPressed: _editProfile,
            icon: const Icon(Icons.person_outline_rounded),
          ),
          IconButton(
            tooltip: 'Keluar',
            onPressed: widget.onSignOut,
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: widget.includeFarmWorkspace
            ? IndexedStack(
                index: _selectedTab,
                children: [
                  _buildOverview(),
                  FarmActivitiesPage(
                    ownerId: _profile.id,
                    roleLabel: _profile.role.label,
                  ),
                  RoleProductionReportPage(ownerId: _profile.id),
                  if (_selectedTab == 3)
                    const ThermalPrinterSettingsPage()
                  else
                    const SizedBox.shrink(),
                ],
              )
            : _buildOverview(),
      ),
      bottomNavigationBar: widget.includeFarmWorkspace
          ? NavigationBar(
              selectedIndex: _selectedTab,
              onDestinationSelected: (index) =>
                  setState(() => _selectedTab = index),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.space_dashboard_outlined),
                  selectedIcon: Icon(Icons.space_dashboard),
                  label: 'Beranda',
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
            )
          : null,
    );
  }

  Widget _buildOverview() => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 720),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        children: [
          Text(
            'Halo, ${_profile.fullName}',
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: Color(0xFF1D2B23),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            widget.description,
            style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [SawitQColors.forest, SawitQColors.leaf],
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              children: [
                const CircleAvatar(
                  backgroundColor: SawitQColors.orange,
                  child: Icon(Icons.eco_rounded, color: Colors.white),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _profile.organizationName.isEmpty
                            ? _profile.role.label
                            : _profile.organizationName,
                        style: const TextStyle(
                          color: Color(0xFFD4E5D8),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Menu utama',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: widget.shortcuts.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.35,
            ),
            itemBuilder: (context, index) =>
                _ShortcutCard(shortcut: widget.shortcuts[index]),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFEAF2EB),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              widget.includeFarmWorkspace
                  ? 'Kelola data kebun, aktivitas panen dan perawatan, serta pantau laporan produksi dari menu bawah.'
                  : 'Akun dan peran tersimpan di Supabase. Data operasional tiap menu akan ditambahkan pada tahap pengembangan modul.',
              style: const TextStyle(
                fontSize: 11,
                height: 1.5,
                color: Color(0xFF3F5B47),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _ShortcutCard extends StatelessWidget {
  const _ShortcutCard({required this.shortcut});

  final RoleShortcut shortcut;

  @override
  Widget build(BuildContext context) {
    return Container(
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: shortcut.onTap,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: SawitQColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [SawitQColors.forest, SawitQColors.leaf],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x1F174B35),
                        blurRadius: 8,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Icon(shortcut.icon, color: Colors.white, size: 22),
                ),
                const SizedBox(height: 9),
                Text(
                  shortcut.title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  shortcut.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
