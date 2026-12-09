import 'package:flutter/material.dart';

import '../../auth/models/user_profile.dart';
import '../../shared/widgets/role_workspace_page.dart';
import 'tbs_price_page.dart';

class OwnerPriceDashboardPage extends StatelessWidget {
  const OwnerPriceDashboardPage({
    required this.profile,
    required this.onSignOut,
    super.key,
  });

  final UserProfile profile;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) => RoleWorkspacePage(
    profile: profile,
    title: 'Administrasi SawitQ',
    description: 'Kelola informasi harga acuan yang dibagikan ke pengguna.',
    onSignOut: onSignOut,
    shortcuts: [
      RoleShortcut(
        'Harga DISBUN',
        'Publikasikan dan perbarui harga acuan TBS DISBUN',
        Icons.account_balance_outlined,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => TbsPricePage(profile: profile),
          ),
        ),
      ),
    ],
  );
}
