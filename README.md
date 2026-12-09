# SawitQ

Aplikasi Flutter untuk ekosistem perkebunan sawit: petani, pembeli TBS, penjual produk perawatan, komunitas, pekerja, kelompok/KUD, dan administrator aplikasi.

## Menjalankan aplikasi

Login dan pendaftaran memakai Supabase Auth. URL project sudah dikonfigurasi. Untuk menggantinya pada build, berikan compile-time variable:

```sh
flutter run --dart-define=SUPABASE_URL=https://YOUR_PROJECT_ID.supabase.co
```

Gunakan URL dasar project (contoh `https://YOUR_PROJECT_ID.supabase.co`), bukan endpoint REST `/rest/v1/`; SDK Supabase membentuk path API sendiri. Publishable key yang diberikan sudah digunakan sebagai kunci publik aplikasi. Jangan pernah menaruh `service_role` key atau rahasia server di aplikasi klien. Mode demo tetap tersedia dari halaman login.

Aktifkan Email Auth di Supabase. Sebelum login/pendaftaran dan penyimpanan kebun digunakan, terapkan migration di folder [supabase/migrations](supabase/README.md) melalui SQL Editor, berurutan berdasarkan timestamp. Migration profil membatasi role ke `petani_mandiri`, `kelompok`, `kud`, dan `pekerja`; migration kebun menyiapkan penyimpanan kebun. Aplikasi membaca role dari `public.profiles` lalu membuka dashboard sesuai role. Role owner tidak dapat dipilih melalui pendaftaran umum.

## Catatan sebelum komersialisasi

Ini adalah fondasi MVP: autentikasi, profil, dan data kebun disimpan di Supabase setelah migration diterapkan. Data panen/laporan dashboard yang lain masih berupa contoh/lokal. Akses kebun saat ini per akun; berbagi data dalam organisasi membutuhkan tabel keanggotaan dan RLS organisasi. Role owner harus diberikan dari lingkungan tepercaya, bukan dari aplikasi klien. Lengkapi alur marketplace, komunitas, pembayaran, privasi, pencadangan, dan audit sebelum peluncuran.

Jalankan pengujian dengan `flutter test`.
