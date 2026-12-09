# Database Supabase

## Struktur

- `migrations/`: perubahan skema SQL berurutan dan dapat diaudit.
- `migrations/20261208000000_profiles_and_roles.sql`: role pendaftaran, profil, trigger pembentukan profil, RLS, dan backfill akun lama.
- `migrations/20261208010000_farms_and_palm_counts.sql`: tabel kebun, jumlah pokok per kategori, indeks, dan kebijakan RLS.
- `migrations/20261208020000_farm_planting_care_harvest.sql`: tahun tanam pertama, batch sisipan bertahun-tahun, RPC pembuatan kebun, aktivitas perawatan, dan catatan panen TBS.
- `migrations/20261208030000_pruning_and_custom_care_types.sql`: pilihan perawatan Pruning/Lainnya dan kolom nama manual.
- `migrations/20261208030100_require_custom_care_name.sql`: validasi database agar jenis Lainnya memiliki nama yang diisi.
- `migrations/20261208040000_editable_profiles_and_farm_display_name.sql`: izin edit data profil dan label kebun pilihan untuk Beranda.
- `migrations/20261208050000_edit_farm_and_sisipan_records.sql`: izin edit detail kebun dan batch sisipan serta sinkronisasi jumlah sisipan.
- `migrations/20261208060000_care_task_completion_actuals.sql`: tanggal selesai, jumlah/biaya aktual, dan catatan hasil pengerjaan tugas.
- `migrations/20261208070000_marketplace.sql`: role pembeli Pabrik/Lapak, katalog produk, pesanan marketplace, RLS, dan RPC transaksi aman.
- `migrations/20261208080000_tbs_price_board.sql`: papan harga TBS Pabrik/Lapak/DISBUN, role internal owner, dan kebijakan RLS publik-login.
- `migrations/20261208090000_tbs_price_chat.sql`: percakapan privat Petani dengan Pabrik/Lapak untuk menanyakan harga TBS.
- `migrations/20261208100000_fertilizer_guides.sql`: tabel panduan dosis pupuk mineral/gambut, soil type tiap kebun, dan data acuan per umur yang dipakai kalkulator.
- `migrations/20261208110000_care_manual_fertilizer_dose.sql`: dosis manual kg/pokok pada tugas pemupukan; kolom jumlah tetap menyimpan total kebutuhan kebun.
- `migrations/20261208120000_harvest_periods.sql`: tanggal mulai dan akhir periode panen, backfill catatan lama, validasi rentang, dan indeks periode.

## Menerapkan skema

Buka file migration di SQL Editor project Supabase dan jalankan berurutan dari timestamp paling lama, atau gunakan Supabase CLI setelah project dikaitkan dengan konfigurasi lokal. Jangan menjalankan file migration berulang secara manual setelah berhasil diterapkan.

Migration membuat profil otomatis untuk akun Auth baru. Role yang diterima pada pendaftaran publik: `petani_mandiri`, `kelompok`, `kud`, `pekerja`, `pabrik`, dan `lapak`. `owner` adalah role internal yang hanya dapat diberikan administrator melalui jalur tepercaya; role tidak bisa dipilih saat mendaftar atau diubah oleh klien. Hak akses profil dibatasi per akun; pengguna dapat memperbarui nama, organisasi, telepon, serta nama kebun tampilan. Kredensial tetap dikelola oleh Supabase Auth.

Pada tugas pemupukan, dosis manual diisi dalam satuan per pokok dan aplikasi menghitung total berdasarkan jumlah pokok normal serta sisipan. Terapkan migration `20261208110000_care_manual_fertilizer_dose.sql` setelah migration `20261208100000_fertilizer_guides.sql` agar dosis per pokok manual juga tersimpan terpisah dari total kebutuhan kebun.
Catatan panen mendukung rentang tanggal inklusif untuk periode beberapa hari. Terapkan migration `20261208120000_harvest_periods.sql` setelah migration sebelumnya; catatan lama otomatis menjadi periode satu hari. Total berat pada ringkasan per periode diatribusikan ke tanggal akhir panen.
Migration kebun menyimpan nama, luas hektare, alamat, serta jumlah pokok Normal, Abnormal, Sisipan, dan Sawit Jantan. Migration terbaru menambahkan tahun tanam pertama dan catatan tahun/jumlah untuk setiap batch sisipan; umur dihitung aplikasi dari tahun tanam. Setiap kebun juga memiliki riwayat perawatan (pemupukan, penyemprotan, kastrasi, sanitasi, pruning, dan jenis Lainnya yang namanya diisi manual) dan panen TBS (Timbang TPH, Bagi Rata, Bagi Tandan). RLS membatasi data kebun dan aktivitas terkait ke akun pemilik; akun petani mandiri, kelompok, dan KUD dapat mengelola kebunnya masing-masing. Berbagi kebun antaranggota organisasi memerlukan skema keanggotaan tersendiri. Untuk produksi, buat kebijakan dan skema terpisah untuk transaksi dan pekerja; jangan pernah menaruh service-role key di aplikasi Flutter.

Marketplace dapat digunakan setelah migration `20261208070000_marketplace.sql` diterapkan. Petani mandiri, kelompok, dan KUD dapat memasang produk; akun Pabrik/Lapak dapat memesan produk, sementara penjual juga dapat bertransaksi sebagai pembeli. Penerimaan pesanan mengurangi stok secara atomik melalui RPC; akses data transaksi dibatasi ke pihak pembeli dan penjual. Migration ini belum otomatis diterapkan ke project Supabase.

Papan harga TBS tersedia setelah migration `20261208080000_tbs_price_board.sql`. Pabrik dan Lapak dapat menerbitkan harga dari akun masing-masing; semua pengguna terautentikasi dapat melihat harga beserta wilayah dan tanggal berlakunya. Akun role `owner` dapat menerbitkan harga DISBUN. Untuk mengaktifkan owner, terapkan migration secara berurutan, lalu tetapkan role pada profil owner yang sudah dibuat administrator dari Supabase SQL Editor/lingkungan tepercaya. Jangan pernah menerima `owner` dari metadata pendaftaran publik atau menaruh service-role key di Flutter.

Chat pertanyaan harga tersedia setelah migration `20261208090000_tbs_price_chat.sql`. Petani mandiri, kelompok, dan KUD dapat memulai percakapan dari kartu harga Pabrik/Lapak; akun Pabrik/Lapak dapat membalas dari menu pesan. Hanya peserta percakapan yang dapat membaca pesan.

Panduan dan kalkulator pemupukan tersedia setelah migration `20261208100000_fertilizer_guides.sql`. Migration menambahkan `farms.soil_type` (mineral/gambut) dan menyimpan dosis per pokok menurut umur serta semester pada tabel panduan yang hanya dapat dibaca akun terautentikasi. Setiap detail kebun menampilkan panduan dan kalkulator berdasarkan umur pokok utama dan batch sisipan yang tercatat. Angka merupakan transkripsi indikatif dari gambar referensi dan perlu divalidasi agronom/analisis tanah sebelum dipakai sebagai rekomendasi operasional.
