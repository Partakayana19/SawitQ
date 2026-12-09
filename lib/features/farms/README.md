# Pengelolaan Kebun

Dipakai bersama oleh Petani Mandiri, Kelompok Sawit, dan KUD.

- `models/palm_farm.dart`: model kebun, umur pokok utama, dan batch sisipan.
- `data/farm_repository.dart`: baca/tambah/hapus kebun serta kelola batch sisipan melalui Supabase.
- `pages/farm_management_page.dart`: daftar dan formulir kebun dengan tahun tanam pertama serta tahun tiap batch sisipan.
- `pages/farm_detail_page.dart`: ringkasan kebun dan tautan ke sisipan, perawatan, dan panen.
- `pages/sisipan_planting_page.dart`: riwayat sisipan berikut umur masing-masing batch.
- Migration database: jalankan berurutan `20261208010000_farms_and_palm_counts.sql` dan `20261208020000_farm_planting_care_harvest.sql` setelah migration profil.

Umur dihitung dari tahun berjalan dikurangi tahun tanam. Setiap batch sisipan terhubung ke kebun melalui `farm_id`; perawatan (pemupukan, penyemprotan, kastrasi, sanitasi) dan panen TBS (Timbang TPH, Bagi Rata, Bagi Tandan) juga dicatat per kebun.

Data disimpan per pemilik akun. Berbagi kebun antaranggota kelompok/KUD membutuhkan model organisasi dan keanggotaan terpisah sebelum diaktifkan.
