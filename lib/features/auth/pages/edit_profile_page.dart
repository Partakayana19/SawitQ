import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../theme/sawitq_theme.dart';
import '../models/user_profile.dart';
import '../services/user_profile_repository.dart';

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({required this.profile, super.key});

  final UserProfile profile;

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _organizationController;
  late final TextEditingController _phoneController;
  late final TextEditingController _preferredFarmController;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.profile.fullName);
    _organizationController = TextEditingController(
      text: widget.profile.organizationName,
    );
    _phoneController = TextEditingController(text: widget.profile.phone ?? '');
    _preferredFarmController = TextEditingController(
      text: widget.profile.preferredFarmName,
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _organizationController.dispose();
    _phoneController.dispose();
    _preferredFarmController.dispose();
    super.dispose();
  }

  String? _validateRequiredName(String? value) {
    final name = value?.trim() ?? '';
    if (name.isEmpty) return 'Nama lengkap wajib diisi.';
    if (name.length > 120) return 'Maksimal 120 karakter.';
    return null;
  }

  String? _validateOrganization(String? value) {
    if ((value?.trim().length ?? 0) > 160) return 'Maksimal 160 karakter.';
    return null;
  }

  String? _validatePhone(String? value) {
    if ((value?.trim().length ?? 0) > 32) return 'Maksimal 32 karakter.';
    return null;
  }

  String? _validatePreferredFarmName(String? value) {
    if ((value?.trim().length ?? 0) > 120) return 'Maksimal 120 karakter.';
    return null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    try {
      final updated = await UserProfileRepository(Supabase.instance.client)
          .updateEditableProfile(
            userId: widget.profile.id,
            fullName: _nameController.text,
            organizationName: _organizationController.text,
            phone: _phoneController.text,
            preferredFarmName: _preferredFarmController.text,
          );
      if (!mounted) return;
      Navigator.of(context).pop(updated);
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Profil gagal disimpan: $error')));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Edit Profil')),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: SawitQColors.paleGreen,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      const CircleAvatar(
                        backgroundColor: SawitQColors.forest,
                        child: Icon(Icons.person_outline, color: Colors.white),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.profile.role == SawitQRole.kelompok
                                  ? 'Profil kelompok'
                                  : widget.profile.role == SawitQRole.kud
                                  ? 'Profil KUD'
                                  : 'Profil akun',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              widget.profile.role.label,
                              style: const TextStyle(
                                color: SawitQColors.mutedText,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                TextFormField(
                  controller: _nameController,
                  textCapitalization: TextCapitalization.words,
                  maxLength: 120,
                  decoration: const InputDecoration(
                    labelText: 'Nama lengkap',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                  validator: _validateRequiredName,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _organizationController,
                  textCapitalization: TextCapitalization.words,
                  maxLength: 160,
                  decoration: const InputDecoration(
                    labelText: 'Nama kelompok / organisasi (opsional)',
                    prefixIcon: Icon(Icons.groups_outlined),
                  ),
                  validator: _validateOrganization,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  maxLength: 32,
                  decoration: const InputDecoration(
                    labelText: 'Nomor telepon (opsional)',
                    prefixIcon: Icon(Icons.phone_outlined),
                  ),
                  validator: _validatePhone,
                ),
                const SizedBox(height: 12),
                if (widget.profile.role == SawitQRole.petaniMandiri) ...[
                  TextFormField(
                    controller: _preferredFarmController,
                    textCapitalization: TextCapitalization.words,
                    maxLength: 120,
                    decoration: const InputDecoration(
                      labelText: 'Nama kebun untuk ditampilkan di Beranda',
                      hintText: 'Contoh: Kebun Sawit Berkah',
                      prefixIcon: Icon(Icons.forest_outlined),
                    ),
                    validator: _validatePreferredFarmName,
                  ),
                  Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: SawitQColors.orangeSoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Text(
                      'Nama ini hanya menjadi nama tampilan di Beranda. Nama dan data kebun pada menu Kebun tidak akan berubah. Kosongkan untuk memakai nama kebun utama.',
                      style: TextStyle(
                        color: SawitQColors.orangeDark,
                        fontSize: 11,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 22),
                SizedBox(
                  height: 50,
                  child: FilledButton.icon(
                    onPressed: _isSaving ? null : _save,
                    icon: _isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save_outlined),
                    label: Text(_isSaving ? 'Menyimpan...' : 'Simpan profil'),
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
