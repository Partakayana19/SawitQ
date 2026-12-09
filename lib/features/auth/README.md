# Autentikasi dan profil

- `models/user_profile.dart`: role resmi dan model profil.
- `services/user_profile_repository.dart`: memuat profil sesuai sesi Supabase.
- `pages/edit_profile_page.dart`: mengubah nama, organisasi, telepon, dan nama kebun yang ditampilkan di Beranda.
- Pembuatan profil dilakukan oleh trigger database di `supabase/migrations/`.
- Terapkan `20261208040000_editable_profiles_and_farm_display_name.sql` sebelum memakai edit profil; nama kebun tampilan tidak mengubah nama kebun pada daftar Kebun.
- Role publik mencakup Petani Mandiri, Kelompok, KUD, Pekerja, Pabrik, dan Lapak. Role internal owner tidak dapat dipilih dari form pendaftaran dan hanya boleh ditetapkan administrator melalui jalur tepercaya.
