# Admin / Owner Aplikasi

Fitur internal untuk owner dan administrator platform. Tidak dapat didaftarkan sebagai role publik.

## Rancangan data awal
- Profil dan status verifikasi akun/organisasi.
- Manajemen peran dan keanggotaan organisasi.
- Kategori marketplace, pengaturan platform, dan moderasi konten.
- Audit log tindakan admin dan laporan penyalahgunaan.

## Keamanan
Operasi hak istimewa harus divalidasi lewat backend tepercaya dan kebijakan RLS. Jangan menaruh service-role key di Flutter atau mempercayai role dari input klien.

Role `owner` bersifat internal dan tidak tersedia pada pendaftaran publik. Pemberian role harus dilakukan administrator melalui Supabase/lingkungan tepercaya. Owner dapat mengelola publikasi harga DISBUN setelah migration papan harga TBS diterapkan.

## Penempatan kode
Halaman di `pages/`, komponen di `widgets/`, model di `models/`, layanan backend di `services/`, dan repository/data contoh di `data/`.
