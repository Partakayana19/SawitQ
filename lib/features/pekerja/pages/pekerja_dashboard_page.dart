import 'package:flutter/material.dart';

import '../../auth/models/user_profile.dart';
import '../../shared/widgets/role_workspace_page.dart';

class PekerjaDashboardPage extends StatelessWidget {
  const PekerjaDashboardPage({
    required this.profile,
    required this.onSignOut,
    super.key,
  });

  final UserProfile profile;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) => RoleWorkspacePage(
    profile: profile,
    title: 'Ruang Pekerja',
    description: 'Lihat tugas lapangan dan catat progres pekerjaan.',
    onSignOut: onSignOut,
    shortcuts: const [
      RoleShortcut('Tugas saya', 'Pekerjaan yang ditugaskan', Icons.task_alt),
      RoleShortcut(
        'Kehadiran',
        'Catatan hadir harian',
        Icons.fact_check_outlined,
      ),
      RoleShortcut(
        'Hasil kerja',
        'Progres dan bukti pekerjaan',
        Icons.photo_camera_outlined,
      ),
      RoleShortcut('Profil', 'Data akun dan kebun', Icons.person_outline),
    ],
  );
}
