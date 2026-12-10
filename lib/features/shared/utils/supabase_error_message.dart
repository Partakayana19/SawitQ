import 'package:supabase_flutter/supabase_flutter.dart';

String userFacingSupabaseError(Object error) {
  if (error is PostgrestException) {
    final code = error.code;
    if (code == 'PGRST204' || code == '42703') {
      return 'Kolom database belum tersedia. Terapkan seluruh migration Supabase terbaru.';
    }
    if (code == '42501' || code == 'PGRST301') {
      return 'Akses ditolak. Pastikan Anda login dan memiliki kebun tersebut.';
    }
    if (code == '22P02') {
      return 'Jenis data belum didukung database. Terapkan migration Supabase terbaru.';
    }
    if (code == '23514' || code == '22003') {
      return 'Nilai melewati batas yang diizinkan. Periksa kembali isian.';
    }
    return 'Supabase $code: ${error.message}';
  }
  if (error is FunctionsFetchException) {
    return 'Layanan pembuatan akun anggota belum dapat dihubungi. Pastikan Edge Function create-organization-member sudah di-deploy ke project Supabase yang benar, lalu periksa koneksi internet.';
  }
  if (error is AuthException) return error.message;
  return error.toString();
}
