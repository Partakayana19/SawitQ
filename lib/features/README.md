# Modul SawitQ

Setiap kebutuhan bisnis dipisahkan per fitur agar halaman, model, data, dan akses Supabase tidak bercampur.

## Modul

- `petani_mandiri/` — pengelolaan kebun petani mandiri.
- `farms/` — pengelolaan data kebun bersama Petani Mandiri, Kelompok, dan KUD.
- `kelompok/` — keanggotaan dan operasional kelompok tani.
- `kud/` — administrasi dan transaksi KUD.
- `perawatan/` — produk serta jadwal perawatan kebun.
- `market/` — jual-beli TBS dan kebutuhan sawit.
- `pekerja/` — pekerja, tugas, dan kehadiran.
- `komunitas/` — diskusi dan informasi komunitas.
- `admin/` — administrasi dan moderasi owner aplikasi.

## Pola isi modul

- `pages/`: layar/halaman Flutter.
- `widgets/`: komponen UI khusus modul.
- `models/`: model/domain type.
- `services/`: integrasi Supabase atau layanan eksternal.
- `data/`: repository, sumber data, dan data contoh.
- `README.md`: ruang lingkup dan rancangan entitas awal.

Skema akun/profil dan kebun beserta RLS awal berada di `supabase/migrations/`. Tabel operasional modul lain belum dibuat; tambahkan migration baru di sana dan kebijakan RLS yang sesuai sebelum menyimpan data produksi.
