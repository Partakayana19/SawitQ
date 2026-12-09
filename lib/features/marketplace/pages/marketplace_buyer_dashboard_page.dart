import 'package:flutter/material.dart';

import '../../auth/models/user_profile.dart';
import '../../shared/widgets/role_workspace_page.dart';
import '../../pricing/pages/tbs_price_page.dart';
import '../../chat/pages/tbs_chat_inbox_page.dart';
import 'marketplace_page.dart';

class MarketplaceBuyerDashboardPage extends StatelessWidget {
  const MarketplaceBuyerDashboardPage({
    required this.profile,
    required this.onSignOut,
    super.key,
  });

  final UserProfile profile;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) => RoleWorkspacePage(
    profile: profile,
    title: profile.role.label,
    description: 'Temukan hasil kebun dan kebutuhan untuk usaha Anda.',
    onSignOut: onSignOut,
    shortcuts: [
      RoleShortcut(
        'Pasar SawitQ',
        'Cari produk, buat pesanan, dan pantau transaksi',
        Icons.storefront_outlined,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => MarketplacePage(profile: profile),
          ),
        ),
      ),
      RoleShortcut(
        'Harga TBS Terbaru',
        'Lihat harga yang dipublikasikan Pabrik, Lapak, dan DISBUN',
        Icons.price_change_outlined,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => TbsPricePage(profile: profile),
          ),
        ),
      ),
      RoleShortcut(
        'Pesan harga TBS',
        'Balas pertanyaan dari Petani dan kelompok',
        Icons.chat_bubble_outline_rounded,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => TbsChatInboxPage(profile: profile),
          ),
        ),
      ),
    ],
  );
}
