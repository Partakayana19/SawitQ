import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../theme/sawitq_theme.dart';
import '../../farms/data/farm_repository.dart';
import '../../farms/pages/farm_management_page.dart';
import '../../auth/models/user_profile.dart';
import '../../shared/utils/supabase_error_message.dart';
import '../data/organization_member_repository.dart';
import '../models/organization_member.dart';

class OrganizationMembersPage extends StatefulWidget {
  const OrganizationMembersPage({
    required this.profile,
    this.embedded = false,
    super.key,
  });

  final UserProfile profile;
  final bool embedded;

  @override
  State<OrganizationMembersPage> createState() =>
      _OrganizationMembersPageState();
}

class _OrganizationMembersPageState extends State<OrganizationMembersPage> {
  late final OrganizationMemberRepository _repository;
  List<OrganizationMember> _members = const [];
  Map<String, List<String>> _farmNamesByMember = const {};
  bool _loading = true;
  bool _saving = false;
  String? _errorMessage;

  bool get _isKud => widget.profile.role == SawitQRole.kud;
  String get _organizationType => _isKud ? 'KUD' : 'kelompok';
  String get _pageTitle => _isKud ? 'Anggota KUD' : 'Anggota Kelompok';

  @override
  void initState() {
    super.initState();
    _repository = OrganizationMemberRepository(Supabase.instance.client);
    _loadMembers();
  }

  Future<void> _loadMembers() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _errorMessage = null;
      });
    }
    try {
      final members = await _repository.fetchForOrganization(widget.profile.id);
      var farmNamesByMember = _farmNamesByMember;
      try {
        final farms = await FarmRepository(
          Supabase.instance.client,
        ).fetchForOwner(widget.profile.id);
        farmNamesByMember = <String, List<String>>{};
        for (final farm in farms) {
          final memberId = farm.memberId;
          if (memberId == null) continue;
          farmNamesByMember.putIfAbsent(memberId, () => []).add(farm.name);
        }
      } catch (error) {
        debugPrint('SawitQ member farm links failed: $error');
      }
      if (!mounted) return;
      setState(() {
        _members = members;
        _farmNamesByMember = farmNamesByMember;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage = userFacingSupabaseError(error);
      });
    }
  }

  Future<void> _addMember() async {
    final draft = await showDialog<_MemberDraft>(
      context: context,
      builder: (_) => const _MemberFormDialog(),
    );
    if (draft == null || !mounted) return;

    setState(() => _saving = true);
    try {
      await _repository.createMemberAccount(
        organizationId: widget.profile.id,
        name: draft.name,
        farmNumber: draft.farmNumber,
        email: draft.email,
        password: draft.password,
      );
      await _loadMembers();
      if (mounted) {
        _showMessage(
          'Akun anggota berhasil dibuat dan siap digunakan untuk login.',
        );
      }
    } catch (error) {
      if (mounted) _showMessage(userFacingSupabaseError(error), isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _addFarmForMember(OrganizationMember member) async {
    final draft = await showFarmCreationSheet(
      context,
      members: [member],
      allowMemberAssociation: true,
      initialMemberId: member.id,
    );
    if (draft == null || !mounted) return;

    setState(() => _saving = true);
    try {
      await FarmRepository(Supabase.instance.client).createFarm(
        name: draft.name,
        areaHectares: draft.areaHectares,
        address: draft.address,
        bmkgAdm4Code: draft.bmkgAdm4Code,
        bmkgLocationLabel: draft.bmkgLocationLabel,
        memberId: member.id,
        soilType: draft.soilType,
        plantingYear: draft.plantingYear,
        normalCount: draft.normalCount,
        abnormalCount: draft.abnormalCount,
        sawitJantanCount: draft.sawitJantanCount,
        sisipanBatches: draft.sisipanBatches,
      );
      await _loadMembers();
      if (mounted) {
        _showMessage('Kebun berhasil ditambahkan untuk ${member.name}.');
      }
    } catch (error) {
      if (mounted) {
        _showMessage(
          'Gagal menambahkan kebun: ${userFacingSupabaseError(error)}',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? const Color(0xFF9B2C2C) : null,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: widget.embedded ? null : AppBar(title: Text(_pageTitle)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: RefreshIndicator(
              onRefresh: _loadMembers,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                children: [
                  Text(
                    widget.profile.organizationName.isEmpty
                        ? _pageTitle
                        : widget.profile.organizationName,
                    style: const TextStyle(
                      color: SawitQColors.text,
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Daftarkan anggota $_organizationType dengan email dan password login.',
                    style: const TextStyle(color: SawitQColors.mutedText),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: SawitQColors.paleGreen,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.groups_rounded,
                          color: SawitQColors.forest,
                          size: 28,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            '${_members.length} anggota terdaftar',
                            style: const TextStyle(
                              color: SawitQColors.forest,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 50,
                    child: FilledButton.icon(
                      onPressed: _saving ? null : _addMember,
                      icon: const Icon(Icons.person_add_alt_1_rounded),
                      label: const Text('Tambah anggota'),
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.all(28),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_errorMessage != null)
                    _MessagePanel(
                      icon: Icons.cloud_off_outlined,
                      message: _errorMessage!,
                      action: TextButton.icon(
                        onPressed: _loadMembers,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Coba lagi'),
                      ),
                    )
                  else if (_members.isEmpty)
                    const _MessagePanel(
                      icon: Icons.person_search_outlined,
                      message:
                          'Belum ada anggota. Tambahkan data anggota pertama.',
                    )
                  else
                    ..._members.map(
                      (member) => _MemberCard(
                        member: member,
                        farmNames: _farmNamesByMember[member.id] ?? const [],
                        onAddFarm: _saving
                            ? null
                            : () => _addFarmForMember(member),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MemberCard extends StatelessWidget {
  const _MemberCard({
    required this.member,
    this.farmNames = const [],
    this.onAddFarm,
  });

  final OrganizationMember member;
  final List<String> farmNames;
  final VoidCallback? onAddFarm;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 10),
    color: SawitQColors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: SawitQColors.border),
    ),
    child: Column(
      children: [
        ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 6,
          ),
          leading: const CircleAvatar(
            backgroundColor: SawitQColors.paleGreen,
            child: Icon(
              Icons.person_outline_rounded,
              color: SawitQColors.forest,
            ),
          ),
          title: Text(
            member.name,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'No. kebun: ${member.farmNumber}'
              '${member.email == null ? '' : '\nEmail login: ${member.email}'}'
              '${farmNames.isEmpty ? '' : '\nKebun terhubung: ${farmNames.join(', ')}'}',
            ),
          ),
          trailing: Icon(
            member.hasLogin
                ? Icons.verified_user_outlined
                : Icons.person_outline,
            color: member.hasLogin
                ? SawitQColors.forest
                : SawitQColors.mutedText,
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: Padding(
            padding: const EdgeInsets.only(right: 12, bottom: 8),
            child: TextButton.icon(
              onPressed: onAddFarm,
              icon: const Icon(Icons.add_home_work_outlined),
              label: const Text('Tambah kebun untuk anggota ini'),
            ),
          ),
        ),
      ],
    ),
  );
}

class _MessagePanel extends StatelessWidget {
  const _MessagePanel({required this.icon, required this.message, this.action});

  final IconData icon;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: SawitQColors.surface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: SawitQColors.border),
    ),
    child: Column(
      children: [
        Icon(icon, size: 34, color: SawitQColors.mutedText),
        const SizedBox(height: 8),
        Text(message, textAlign: TextAlign.center),
        if (action != null) ...[const SizedBox(height: 6), action!],
      ],
    ),
  );
}

class _MemberDraft {
  const _MemberDraft({
    required this.name,
    required this.farmNumber,
    required this.email,
    required this.password,
  });

  final String name;
  final String farmNumber;
  final String email;
  final String password;
}

class _MemberFormDialog extends StatefulWidget {
  const _MemberFormDialog();

  @override
  State<_MemberFormDialog> createState() => _MemberFormDialogState();
}

class _MemberFormDialogState extends State<_MemberFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _farmNumberController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _nameController.dispose();
    _farmNumberController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Tambah anggota'),
    content: SingleChildScrollView(
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _nameController,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              maxLength: 120,
              decoration: const InputDecoration(
                labelText: 'Nama anggota',
                prefixIcon: Icon(Icons.person_outline),
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Nama anggota wajib diisi.'
                  : null,
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _farmNumberController,
              maxLength: 64,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'No. kebun anggota',
                prefixIcon: Icon(Icons.tag_outlined),
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'No. kebun wajib diisi.'
                  : null,
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.newUsername],
              decoration: const InputDecoration(
                labelText: 'Email login anggota',
                prefixIcon: Icon(Icons.email_outlined),
              ),
              validator: (value) {
                final email = value?.trim() ?? '';
                return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)
                    ? null
                    : 'Masukkan email yang valid.';
              },
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _passwordController,
              obscureText: _obscurePassword,
              autofillHints: const [AutofillHints.newPassword],
              decoration: InputDecoration(
                labelText: 'Password awal',
                helperText: 'Minimal 8 karakter. Tidak disimpan oleh aplikasi.',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  tooltip: _obscurePassword
                      ? 'Tampilkan password'
                      : 'Sembunyikan password',
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
              ),
              validator: (value) => (value?.length ?? 0) < 8
                  ? 'Password minimal 8 karakter.'
                  : null,
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(
        onPressed: () {
          if (!_formKey.currentState!.validate()) return;
          Navigator.pop(
            context,
            _MemberDraft(
              name: _nameController.text.trim(),
              farmNumber: _farmNumberController.text.trim(),
              email: _emailController.text.trim(),
              password: _passwordController.text,
            ),
          );
        },
        child: const Text('Buat akun anggota'),
      ),
    ],
  );
}
