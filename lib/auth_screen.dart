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
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 820;
            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: isWide ? 36 : 20,
                vertical: isWide ? 28 : 18,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - (isWide ? 56 : 36),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: isWide ? 1040 : 470),
                    child: isWide
                        ? Row(
                            children: [
                              Expanded(
                                flex: 11,
                                child: _brandPanel(expanded: true),
                              ),
                              const SizedBox(width: 28),
                              Expanded(
                                flex: 9,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _authCard(),
                                    const SizedBox(height: 12),
                                    _authFooter(),
                                  ],
                                ),
                              ),
                            ],
                          )
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _brandPanel(),
                              const SizedBox(height: 16),
                              _authCard(),
                              const SizedBox(height: 10),
                              _authFooter(),
                            ],
                          ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _brandPanel({bool expanded = false}) => Container(
    padding: EdgeInsets.all(expanded ? 34 : 0),
    decoration: expanded
        ? BoxDecoration(
            color: const Color(0xFFE9F0E8),
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: const Color(0xFFDDE7DD)),
          )
        : null,
    child: expanded
        ? _desktopBrandContent()
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _brandRow(),
              const SizedBox(height: 26),
              const Text(
                'Ekosistem sawit\ndalam satu genggaman.',
                style: TextStyle(
                  color: SawitQColors.text,
                  fontSize: 26,
                  height: 1.12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.8,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Kelola kebun dan hasil usaha dengan lebih mudah.',
                style: TextStyle(
                  color: SawitQColors.mutedText,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
            ],
          ),
  );

  Widget _brandRow() => Row(
    children: [
      Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: SawitQColors.paleGreen,
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Icon(
          Icons.eco_rounded,
          color: SawitQColors.forest,
          size: 24,
        ),
      ),
      const SizedBox(width: 11),
      const Text(
        'SawitQ',
        style: TextStyle(
          color: SawitQColors.forest,
          fontSize: 21,
          fontWeight: FontWeight.w900,
          letterSpacing: -.4,
        ),
      ),
      const Spacer(),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: SawitQColors.paleGreen,
          borderRadius: BorderRadius.circular(30),
        ),
        child: const Text(
          'UNTUK PETANI',
          style: TextStyle(
            color: SawitQColors.forest,
            fontSize: 8,
            letterSpacing: .5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    ],
  );

  Widget _desktopBrandContent() => Stack(
    children: [
      Positioned(
        right: -12,
        bottom: -4,
        child: Icon(
          Icons.eco_rounded,
          size: 190,
          color: SawitQColors.forest.withValues(alpha: .055),
        ),
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _brandRow(),
          const SizedBox(height: 48),
          const Text(
            'Ekosistem sawit\ndalam satu genggaman.',
            style: TextStyle(
              color: SawitQColors.forest,
              fontSize: 38,
              height: 1.12,
              fontWeight: FontWeight.w800,
              letterSpacing: -1,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Kelola kebun, kerja sama, dan hasil usaha dengan lebih mudah.',
            style: TextStyle(
              color: SawitQColors.mutedText,
              fontSize: 14,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 34),
          const _BrandFeature(
            icon: Icons.park_outlined,
            label: 'Data kebun dan aktivitas dalam satu tempat',
          ),
          const SizedBox(height: 15),
          const _BrandFeature(
            icon: Icons.groups_outlined,
            label: 'Terhubung dengan kelompok dan mitra',
          ),
          const SizedBox(height: 15),
          const _BrandFeature(
            icon: Icons.trending_up_rounded,
            label: 'Pantau produksi dan perkembangan usaha',
          ),
        ],
      ),
    ],
  );

  Widget _authCard() => Container(
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      color: SawitQColors.surface,
      borderRadius: BorderRadius.circular(28),
      border: Border.all(color: const Color(0xFFE8EDE7)),
      boxShadow: [
        BoxShadow(
          color: const Color(0xFF314A38).withValues(alpha: .045),
          blurRadius: 32,
          offset: const Offset(0, 14),
        ),
      ],
    ),
    child: Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _isRegistering ? 'Buat akun SawitQ' : 'Selamat datang kembali',
            style: const TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w800,
              color: SawitQColors.text,
              letterSpacing: -.35,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            _isRegistering
                ? 'Mulai kelola aktivitas sawitmu.'
                : 'Masuk untuk melanjutkan ke ruang kerjamu.',
            style: const TextStyle(fontSize: 12, color: SawitQColors.mutedText),
          ),
          const SizedBox(height: 20),
          if (_isRegistering) ...[
            _input(
              controller: _nameController,
              label: 'Nama lengkap',
              icon: Icons.person_outline,
              validator: (value) => value == null || value.trim().isEmpty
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
              decoration: _decoration('Peran di SawitQ', Icons.badge_outlined),
              items: _memberRoles.entries
                  .map(
                    (entry) => DropdownMenuItem(
                      value: entry.key,
                      child: Text(entry.value),
                    ),
                  )
                  .toList(),
              onChanged: (value) =>
                  setState(() => _role = value ?? _memberRoles.keys.first),
            ),
            const SizedBox(height: 12),
          ],
          _input(
            controller: _emailController,
            label: 'Email',
            icon: Icons.email_outlined,
            keyboardType: TextInputType.emailAddress,
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Email wajib diisi.';
              }
              if (!value.contains('@')) return 'Format email belum benar.';
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _passwordController,
            obscureText: _obscurePassword,
            decoration: _decoration('Kata sandi', Icons.lock_outline).copyWith(
              suffixIcon: IconButton(
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              ),
            ),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Kata sandi wajib diisi.';
              }
              if (_isRegistering && value.length < 6) {
                return 'Gunakan minimal 6 karakter.';
              }
              return null;
            },
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 12),
            Text(
              _errorMessage!,
              style: const TextStyle(color: Color(0xFFB3261E), fontSize: 12),
            ),
          ],
          const SizedBox(height: 18),
          SizedBox(
            height: 50,
            child: FilledButton(
              onPressed: _isLoading ? null : _submit,
              child: _isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(_isRegistering ? 'Daftar akun' : 'Masuk'),
            ),
          ),
          const SizedBox(height: 8),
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
  );

  Widget _authFooter() => Column(
    children: [
      if (!widget.supabaseConfigured) ...[
        const _ConfigNotice(),
        const SizedBox(height: 8),
      ],
      TextButton.icon(
        onPressed: widget.onDemo,
        icon: const Icon(Icons.visibility_outlined, size: 18),
        label: const Text('Jelajahi demo aplikasi'),
      ),
      if (_isRegistering)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            'Akun owner aplikasi hanya dapat diberikan oleh administrator.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              height: 1.5,
              color: Colors.grey.shade600,
            ),
          ),
        ),
    ],
  );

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
    fillColor: const Color(0xFFF7F9F6),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(15),
      borderSide: BorderSide.none,
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(15),
      borderSide: const BorderSide(color: Color(0xFFF0F3EF)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(15),
      borderSide: const BorderSide(color: SawitQColors.leaf, width: 1.4),
    ),
  );
}

class _BrandFeature extends StatelessWidget {
  const _BrandFeature({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .72),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, size: 18, color: SawitQColors.forest),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Text(
          label,
          style: const TextStyle(
            color: SawitQColors.text,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    ],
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
