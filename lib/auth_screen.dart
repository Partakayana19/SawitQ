import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'theme/sawitq_theme.dart';

const _memberRoles = <String, String>{
  'petani_mandiri': 'Petani Mandiri',
  'kelompok': 'Kelompok Sawit',
  'kud': 'KUD Sawit',
  'pekerja': 'Pekerja Kebun',
  'pabrik': 'Pabrik',
  'lapak': 'Lapak',
};

class AuthScreen extends StatefulWidget {
  const AuthScreen({
    required this.supabaseConfigured,
    required this.onDemo,
    super.key,
  });

  final bool supabaseConfigured;
  final VoidCallback onDemo;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _organizationController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  String _role = _memberRoles.keys.first;
  bool _isRegistering = false;
  bool _isLoading = false;
  bool _obscurePassword = true;
  String? _errorMessage;

  @override
  void dispose() {
    _nameController.dispose();
    _organizationController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!widget.supabaseConfigured) {
      setState(() => _errorMessage = 'URL Supabase belum dikonfigurasi.');
      return;
    }
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final auth = Supabase.instance.client.auth;
      if (_isRegistering) {
        final response = await auth.signUp(
          email: _emailController.text.trim(),
          password: _passwordController.text,
          data: {
            'full_name': _nameController.text.trim(),
            'role': _role,
            'organization_name': _organizationController.text.trim(),
          },
        );
        if (mounted && response.session == null) {
          _showMessage(
            'Pendaftaran berhasil. Periksa email untuk verifikasi akun.',
          );
        }
      } else {
        await auth.signInWithPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
      }
    } on AuthException catch (error) {
      if (mounted) setState(() => _errorMessage = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _errorMessage =
              'Tidak dapat terhubung. Periksa konfigurasi dan jaringan.',
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SawitQColors.canvas,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [SawitQColors.forest, SawitQColors.leaf],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(26),
                      boxShadow: [
                        BoxShadow(
                          color: SawitQColors.forest.withValues(alpha: .16),
                          blurRadius: 22,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: SawitQColors.orange,
                                borderRadius: BorderRadius.circular(15),
                              ),
                              child: const Icon(
                                Icons.eco_rounded,
                                color: Colors.white,
                                size: 26,
                              ),
                            ),
                            const SizedBox(width: 11),
                            const Text(
                              'SawitQ',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 21,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -.4,
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: .13),
                                borderRadius: BorderRadius.circular(30),
                              ),
                              child: const Text(
                                'EKOSISTEM',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 8,
                                  letterSpacing: .5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 23),
                        const Text(
                          'Ekosistem sawit\ndalam satu genggaman.',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            height: 1.15,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -.5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Kelola kebun, kerja sama, dan hasil usaha dengan lebih mudah.',
                          style: TextStyle(
                            color: Color(0xFFDCE9DF),
                            fontSize: 12,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: const Color(0xFFEBEFEB)),
                      boxShadow: [
                        BoxShadow(
                          color: SawitQColors.forest.withValues(alpha: .06),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            _isRegistering
                                ? 'Buat akun SawitQ'
                                : 'Selamat datang kembali',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF24352A),
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            _isRegistering
                                ? 'Daftar sebagai bagian dari ekosistem sawit.'
                                : 'Masuk untuk mengelola aktivitas sawitmu.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                            ),
                          ),
                          const SizedBox(height: 20),
                          if (_isRegistering) ...[
                            _input(
                              controller: _nameController,
                              label: 'Nama lengkap',
                              icon: Icons.person_outline,
                              validator: (value) =>
                                  value == null || value.trim().isEmpty
                                  ? 'Nama wajib diisi.'
                                  : null,
                            ),
                            const SizedBox(height: 12),
                            _input(
                              controller: _organizationController,
                              label: 'Nama kebun / kelompok / KUD (opsional)',
                              icon: Icons.groups_outlined,
                              requiredField: false,
                            ),
                            const SizedBox(height: 12),
                            DropdownButtonFormField<String>(
                              initialValue: _role,
                              decoration: _decoration(
                                'Peran di SawitQ',
                                Icons.badge_outlined,
                              ),
                              items: _memberRoles.entries
                                  .map(
                                    (entry) => DropdownMenuItem(
                                      value: entry.key,
                                      child: Text(entry.value),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (value) => setState(
                                () => _role = value ?? _memberRoles.keys.first,
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          _input(
                            controller: _emailController,
                            label: 'Email',
                            icon: Icons.email_outlined,
                            keyboardType: TextInputType.emailAddress,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty)
                                return 'Email wajib diisi.';
                              if (!value.contains('@'))
                                return 'Format email belum benar.';
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            decoration:
                                _decoration(
                                  'Kata sandi',
                                  Icons.lock_outline,
                                ).copyWith(
                                  suffixIcon: IconButton(
                                    onPressed: () => setState(
                                      () =>
                                          _obscurePassword = !_obscurePassword,
                                    ),
                                    icon: Icon(
                                      _obscurePassword
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                    ),
                                  ),
                                ),
                            validator: (value) {
                              if (value == null || value.isEmpty)
                                return 'Kata sandi wajib diisi.';
                              if (_isRegistering && value.length < 6)
                                return 'Gunakan minimal 6 karakter.';
                              return null;
                            },
                          ),
                          if (_errorMessage != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              _errorMessage!,
                              style: const TextStyle(
                                color: Color(0xFFB3261E),
                                fontSize: 12,
                              ),
                            ),
                          ],
                          const SizedBox(height: 18),
                          SizedBox(
                            height: 50,
                            child: FilledButton(
                              onPressed: _isLoading ? null : _submit,
                              style: FilledButton.styleFrom(
                                backgroundColor: SawitQColors.forest,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: _isLoading
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Text(
                                      _isRegistering ? 'Daftar akun' : 'Masuk',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextButton(
                            onPressed: _isLoading
                                ? null
                                : () => setState(() {
                                    _isRegistering = !_isRegistering;
                                    _errorMessage = null;
                                  }),
                            child: Text(
                              _isRegistering
                                  ? 'Sudah punya akun? Masuk'
                                  : 'Belum punya akun? Daftar',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (!widget.supabaseConfigured) const _ConfigNotice(),
                  TextButton.icon(
                    onPressed: widget.onDemo,
                    icon: const Icon(Icons.visibility_outlined, size: 18),
                    label: const Text('Jelajahi demo aplikasi'),
                  ),
                  if (_isRegistering)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'Akun owner aplikasi hanya dapat diberikan oleh administrator, bukan melalui pendaftaran umum.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.5,
                          color: Colors.grey.shade600,
                        ),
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

  Widget _input({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
    bool requiredField = true,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      textInputAction: TextInputAction.next,
      decoration: _decoration(label, icon),
      validator: requiredField ? validator : null,
    );
  }

  InputDecoration _decoration(String label, IconData icon) => InputDecoration(
    labelText: label,
    prefixIcon: Icon(icon, size: 20),
    filled: true,
    fillColor: SawitQColors.surface,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(13),
      borderSide: const BorderSide(color: SawitQColors.border),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(13),
      borderSide: const BorderSide(color: SawitQColors.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(13),
      borderSide: const BorderSide(color: SawitQColors.forest, width: 1.4),
    ),
  );
}

class _ConfigNotice extends StatelessWidget {
  const _ConfigNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: SawitQColors.orangeSoft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: SawitQColors.orangeDark, size: 20),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Supabase belum tersambung. Atur SUPABASE_URL dari dashboard project untuk mengaktifkan login dan pendaftaran.',
              style: TextStyle(
                fontSize: 11,
                height: 1.5,
                color: SawitQColors.orangeDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
