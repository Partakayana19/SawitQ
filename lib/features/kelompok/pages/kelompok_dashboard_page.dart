import 'package:flutter/material.dart';

import '../../auth/models/user_profile.dart';
import '../../aktivitas/pages/farm_activities_page.dart';
import '../../finance/pages/finance_dashboard_page.dart';
import '../../marketplace/pages/marketplace_page.dart';
import '../../organization_members/pages/organization_management_page.dart';
import '../../pricing/pages/tbs_price_page.dart';
import '../../shared/widgets/role_workspace_page.dart';
import '../../shared/pages/role_production_report_page.dart';

class KelompokDashboardPage extends StatelessWidget {
  const KelompokDashboardPage({
    required this.profile,
    required this.onSignOut,
    super.key,
  });

  final UserProfile profile;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) => RoleWorkspacePage(
    profile: profile,
    title: 'Ruang Kelompok',
    description: 'Kelola anggota dan kegiatan kelompok sawit.',
    onSignOut: onSignOut,
    includeFarmWorkspace: true,
    shortcuts: [
      RoleShortcut(
        'Anggota & Kebun',
        'Kelola anggota dan tautkan kebunnya',
        Icons.groups_outlined,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => OrganizationManagementPage(profile: profile),
          ),
        ),
      ),
      RoleShortcut(
        'Keuangan',
        'Gajian, potongan, simpan pinjam anggota',
        Icons.account_balance_wallet_outlined,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => FinanceDashboardPage(profile: profile),
          ),
        ),
      ),
      RoleShortcut(
        'Rekap panen',
        'Produksi dan setoran TBS',
        Icons.agriculture,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => RoleProductionReportPage(ownerId: profile.id),
          ),
        ),
      ),
      RoleShortcut(
        'Aktivitas',
        'Riwayat panen dan perawatan kebun',
        Icons.checklist_outlined,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => FarmActivitiesPage(
              ownerId: profile.id,
              roleLabel: profile.role.label,
            ),
          ),
        ),
      ),
      RoleShortcut(
        'Pasar SawitQ',
        'Jual hasil kelompok dan beli kebutuhan kebun',
        Icons.storefront_outlined,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => MarketplacePage(profile: profile),
          ),
        ),
      ),
      RoleShortcut(
        'Harga TBS Terbaru',
        'Pantau harga Pabrik, Lapak, dan DISBUN',
        Icons.price_change_outlined,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => TbsPricePage(profile: profile),
          ),
        ),
      ),
    ],
  );
}
