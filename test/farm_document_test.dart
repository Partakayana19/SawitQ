import 'package:flutter_test/flutter_test.dart';
import 'package:sawitq/features/farms/models/farm_document.dart';

void main() {
  test('FarmDocument memuat nama, keterangan, kategori, dan metadata file', () {
    final document = FarmDocument.fromMap({
      'id': 'doc-1',
      'farm_id': 'farm-1',
      'title': 'Kwitansi pupuk',
      'description': 'Pembelian pupuk untuk Blok A',
      'category': 'receipt',
      'storage_path': 'farm-1/doc-1.pdf',
      'content_type': 'application/pdf',
      'file_size': 2048,
      'created_at': '2026-12-10T10:00:00Z',
    });

    expect(document.title, 'Kwitansi pupuk');
    expect(document.description, 'Pembelian pupuk untuk Blok A');
    expect(document.categoryLabel, 'Kwitansi');
    expect(document.isPdf, isTrue);
    expect(document.fileExtension, 'pdf');
    expect(document.fileSize, 2048);
  });

  test('dokumen lama tetap memiliki keterangan cadangan', () {
    final document = FarmDocument.fromMap({
      'id': 'doc-old',
      'farm_id': 'farm-1',
      'title': 'Dokumen lama',
      'category': 'other',
      'storage_path': 'farm-1/old.jpg',
      'content_type': 'image/jpeg',
      'file_size': 1024,
      'created_at': '2026-12-10T10:00:00Z',
    });

    expect(document.description, 'Tanpa keterangan');
    expect(document.isImage, isTrue);
    expect(document.fileExtension, 'jpg');
    expect(document.storagePaths, ['farm-1/old.jpg']);
    expect(document.hasMultiplePages, isFalse);
  });

  test('dokumen gambar multi-halaman mempertahankan urutan halaman', () {
    final document = FarmDocument.fromMap({
      'id': 'doc-pages',
      'farm_id': 'farm-1',
      'title': 'Surat tanah',
      'description': 'Semua halaman surat tanah',
      'category': 'land_title',
      'storage_path': 'farm-1/surat-page-01.jpg',
      'storage_paths': ['farm-1/surat-page-01.jpg', 'farm-1/surat-page-02.png'],
      'page_content_types': ['image/jpeg', 'image/png'],
      'page_file_sizes': [1024, 2048],
      'content_type': 'image/jpeg',
      'file_size': 3072,
      'created_at': '2026-12-10T10:00:00Z',
    });

    expect(document.hasMultiplePages, isTrue);
    expect(document.storagePaths, [
      'farm-1/surat-page-01.jpg',
      'farm-1/surat-page-02.png',
    ]);
    expect(document.extensionForPage(0), 'jpg');
    expect(document.extensionForPage(1), 'png');
  });
}
