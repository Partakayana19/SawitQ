# Perawatan

Fitur pencatatan perawatan kebun dan sarana pendukungnya.

Jenis aktivitas yang tersedia meliputi pemupukan, penyemprotan, kastrasi,
sanitasi, pruning, serta Lainnya dengan nama perawatan yang dapat diketik.
Migration `20261208030000_pruning_and_custom_care_types.sql` dan
`20261208030100_require_custom_care_name.sql` perlu diterapkan setelah migration
perawatan/panen sebelum menggunakan dua jenis baru.

## Rancangan data awal
- Katalog produk: pupuk, pestisida, alat, dosis, satuan, dan petunjuk.
- Jadwal perawatan per kebun/blok.
- Catatan penggunaan produk, biaya, pelaksana, dan hasil.
- Pengingat inspeksi atau pemupukan.

## Penempatan kode
Halaman di `pages/`, komponen di `widgets/`, model di `models/`, layanan di `services/`, dan repository/data contoh di `data/`.
