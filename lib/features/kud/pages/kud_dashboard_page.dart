import 'package:flutter/material.dart';

import '../../auth/models/user_profile.dart';
import '../../marketplace/pages/marketplace_page.dart';
import '../../organization_members/pages/organization_management_page.dart';
import '../../pricing/pages/tbs_price_page.dart';
import '../../shared/widgets/role_workspace_page.dart';

class KudDashboardPage extends StatelessWidget {
  const KudDashboardPage({
    required this.profile,
    required this.onSignOut,
    super.key,
  });

  final UserProfile profile;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) => RoleWorkspacePage(
    profile: profile,
    title: 'Ruang KUD',
    description: 'Pantau layanan koperasi dan transaksi anggota.',
    onSignOut: onSignOut,
    shortcuts: [
      RoleShortcut(
        'Penerimaan TBS',
        'Timbang dan catat hasil',
        Icons.scale_outlined,
      ),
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
        'Transaksi',
        'Pembayaran dan simpanan',
        Icons.receipt_long_outlined,
      ),
      RoleShortcut(
        'Laporan',
        'Ringkasan usaha KUD',
        Icons.insert_chart_outlined,
      ),
      RoleShortcut(
        'Pasar SawitQ',
        'Jual hasil anggota dan kebutuhan kebun',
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
