import 'package:flutter/material.dart';

import '../../auth/models/user_profile.dart';
import '../../farms/pages/farm_management_page.dart';
import 'organization_members_page.dart';

class OrganizationManagementPage extends StatelessWidget {
  const OrganizationManagementPage({required this.profile, super.key});

  final UserProfile profile;

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Anggota & Kebun'),
        bottom: const TabBar(
          tabs: [
            Tab(icon: Icon(Icons.groups_outlined), text: 'Anggota'),
            Tab(icon: Icon(Icons.park_outlined), text: 'Kebun'),
          ],
        ),
      ),
      body: TabBarView(
        children: [
          OrganizationMembersPage(profile: profile, embedded: true),
          FarmManagementPage(
            ownerId: profile.id,
            roleLabel: profile.role.label,
            embedded: true,
            allowMemberAssociation: true,
          ),
        ],
      ),
    ),
  );
}
