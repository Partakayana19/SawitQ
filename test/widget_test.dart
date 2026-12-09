import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sawitq/main.dart';

void main() {
  testWidgets('login tampil dan demo dapat membuka dashboard', (tester) async {
    await tester.pumpWidget(const SawitQApp());
    expect(find.text('Selamat datang kembali'), findsOneWidget);
    expect(find.text('URL Supabase belum dikonfigurasi.'), findsNothing);

    await tester.ensureVisible(find.text('Jelajahi demo aplikasi'));
    await tester.tap(find.text('Jelajahi demo aplikasi'));
    await tester.pumpAndSettle();

    expect(find.text('SawitQ'), findsOneWidget);
    expect(find.text('Selamat pagi, Gede 👋'), findsOneWidget);
    expect(find.text('Kebun Sumber Rezeki'), findsOneWidget);

    await tester.tap(find.text('Kebun').last);
    await tester.pumpAndSettle();

    expect(find.text('Data kebun'), findsOneWidget);
    expect(find.text('Blok A'), findsOneWidget);
  });

  testWidgets('hasil panen baru menambah produksi bulan ini', (tester) async {
    await tester.pumpWidget(const SawitQApp());
    await tester.ensureVisible(find.text('Jelajahi demo aplikasi'));
    await tester.tap(find.text('Jelajahi demo aplikasi'));
    await tester.pumpAndSettle();

    final harvestAction = find.text('Catat panen').first;
    await tester.ensureVisible(harvestAction);
    await tester.tap(harvestAction);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '1200');
    await tester.tap(find.text('Simpan catatan'));
    await tester.pumpAndSettle();

    expect(find.text('19.8 ton'), findsOneWidget);
    expect(find.text('Catatan panen berhasil ditambahkan.'), findsOneWidget);
  });

  testWidgets('form pendaftaran menyediakan empat jenis akun', (tester) async {
    await tester.pumpWidget(const SawitQApp());
    await tester.ensureVisible(find.text('Belum punya akun? Daftar'));
    await tester.tap(find.text('Belum punya akun? Daftar'));
    await tester.pumpAndSettle();

    expect(find.text('Petani Mandiri'), findsOneWidget);
    final roleDropdown = find.byType(DropdownButtonFormField<String>);
    await tester.ensureVisible(roleDropdown);
    await tester.tap(roleDropdown);
    await tester.pumpAndSettle();

    expect(find.text('Kelompok Sawit'), findsOneWidget);
    expect(find.text('KUD Sawit'), findsOneWidget);
    expect(find.text('Pekerja Kebun'), findsOneWidget);
    expect(find.text('Owner aplikasi'), findsNothing);
  });
}
