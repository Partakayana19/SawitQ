import 'package:flutter/material.dart';

import '../../auth/models/user_profile.dart';
import '../../farms/pages/farm_management_page.dart';
import '../../marketplace/pages/marketplace_page.dart';
import '../../pricing/pages/tbs_price_page.dart';
import '../../shared/widgets/role_workspace_page.dart';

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
    shortcuts: [
      RoleShortcut('Anggota', 'Data dan status anggota', Icons.groups_outlined),
      RoleShortcut(
        'Kebun',
        'Tambah dan kelola kebun kelompok',
        Icons.park_outlined,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => FarmManagementPage(
              ownerId: profile.id,
              roleLabel: profile.role.label,
            ),
          ),
        ),
      ),
      RoleShortcut(
        'Rekap panen',
        'Produksi dan setoran TBS',
        Icons.agriculture,
      ),
      RoleShortcut('Agenda', 'Rapat dan pengumuman', Icons.event_note_outlined),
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
