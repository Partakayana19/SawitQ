# SawitQ design system

- `sawitq_theme.dart` menyediakan `SawitQTheme.light` sebagai tema global Material 3.
- `SawitQColors` menjadi sumber token warna hijau kebun, oranye, background lembut, surface, border, dan teks.
- Terapkan tema melalui properti `theme` di `MaterialApp`; halaman fitur sebaiknya menggunakan `Theme.of(context)` atau token `SawitQColors` alih-alih mendefinisikan palet baru.
- Komponen global yang sudah diselaraskan: scaffold, app bar, navigasi bawah, field input, tombol, dan snackbar.
