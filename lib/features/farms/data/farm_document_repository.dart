import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/farm_document.dart';

class FarmDocumentRepository {
  FarmDocumentRepository(this._client);

  static const bucket = 'farm-private-documents';
  static const maxFileSizeBytes = 15 * 1024 * 1024;
  static const maxPagesPerDocument = 10;

  final SupabaseClient _client;

  Future<List<FarmDocument>> fetchForFarm(String farmId) async {
    final rows = await _client
        .from('farm_documents')
        .select()
        .eq('farm_id', farmId)
        .order('created_at', ascending: false);
    return rows
        .map((row) => FarmDocument.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<Set<String>> fetchFarmIdsWithDocuments(List<String> farmIds) async {
    if (farmIds.isEmpty) return const {};
    final rows = await _client
        .from('farm_documents')
        .select('farm_id')
        .inFilter('farm_id', farmIds);
    return rows.map((row) => row['farm_id'] as String).toSet();
  }

  Future<void> upload({
    required String farmId,
    required String title,
    required String description,
    required String category,
    required String fileName,
    required String contentType,
    required Uint8List bytes,
  }) => uploadPages(
    farmId: farmId,
    title: title,
    description: description,
    category: category,
    pages: [
      FarmDocumentUploadPage(
        fileName: fileName,
        contentType: contentType,
        bytes: bytes,
      ),
    ],
  );

  Future<void> uploadPages({
    required String farmId,
    required String title,
    required String description,
    required String category,
    required List<FarmDocumentUploadPage> pages,
    void Function(int uploadedCount)? onPageUploaded,
  }) async {
    if (title.trim().isEmpty || title.trim().length > 120) {
      throw ArgumentError('Nama dokumen harus berisi 1–120 karakter.');
    }
    if (description.trim().isEmpty || description.trim().length > 500) {
      throw ArgumentError('Keterangan harus berisi 1–500 karakter.');
    }
    if (pages.isEmpty || pages.length > maxPagesPerDocument) {
      throw ArgumentError('Pilih antara 1 dan $maxPagesPerDocument halaman.');
    }
    if (pages.length > 1 &&
        pages.any((page) => !page.contentType.startsWith('image/'))) {
      throw ArgumentError(
        'Beberapa halaman sekaligus hanya didukung untuk gambar.',
      );
    }
    for (final page in pages) {
      if (page.bytes.isEmpty || page.bytes.length > maxFileSizeBytes) {
        throw ArgumentError('Ukuran setiap halaman harus maksimal 15 MB.');
      }
      if (!_matchesSignature(page.contentType, page.bytes)) {
        throw ArgumentError(
          'Isi file ${page.fileName} tidak sesuai formatnya.',
        );
      }
    }
    final userId = _client.auth.currentUser?.id;
    if (userId == null) throw StateError('Sesi pengguna telah berakhir.');

    final uploadedPaths = <String>[];
    try {
      for (var index = 0; index < pages.length; index++) {
        final page = pages[index];
        final extension = page.fileName.contains('.')
            ? page.fileName.split('.').last.toLowerCase()
            : 'bin';
        final path = _storagePath(
          farmId,
          title,
          extension,
          pageNumber: index + 1,
        );
        await _client.storage
            .from(bucket)
            .uploadBinary(
              path,
              page.bytes,
              fileOptions: FileOptions(
                contentType: page.contentType,
                upsert: false,
              ),
            );
        uploadedPaths.add(path);
        onPageUploaded?.call(uploadedPaths.length);
      }
      await _client.from('farm_documents').insert({
        'farm_id': farmId,
        'uploaded_by': userId,
        'title': title.trim(),
        'description': description.trim(),
        'category': category,
        'storage_path': uploadedPaths.first,
        'storage_paths': uploadedPaths,
        'content_type': pages.first.contentType,
        'page_content_types': pages.map((page) => page.contentType).toList(),
        'page_file_sizes': pages.map((page) => page.bytes.length).toList(),
        'file_size': pages.fold<int>(
          0,
          (total, page) => total + page.bytes.length,
        ),
      });
    } catch (_) {
      if (uploadedPaths.isNotEmpty) {
        await _client.storage.from(bucket).remove(uploadedPaths);
      }
      rethrow;
    }
  }

  Future<String> createSignedUrl(String path) =>
      _client.storage.from(bucket).createSignedUrl(path, 60 * 5);

  Future<Uint8List> download(String path) =>
      _client.storage.from(bucket).download(path);

  Future<void> updateMetadata({
    required FarmDocument document,
    required String title,
    required String description,
    required String category,
  }) async {
    if (title.trim().isEmpty || title.trim().length > 120) {
      throw ArgumentError('Nama dokumen harus berisi 1–120 karakter.');
    }
    if (description.trim().isEmpty || description.trim().length > 500) {
      throw ArgumentError('Keterangan harus berisi 1–500 karakter.');
    }
    final oldPaths = document.storagePaths;
    final newPaths = title.trim() == document.title
        ? oldPaths
        : [
            for (var index = 0; index < oldPaths.length; index++)
              _storagePath(
                document.farmId,
                title,
                oldPaths[index].split('.').last,
                pageNumber: index + 1,
              ),
          ];
    final movedPaths = <int>[];
    try {
      for (var index = 0; index < oldPaths.length; index++) {
        if (newPaths[index] == oldPaths[index]) continue;
        await _client.storage
            .from(bucket)
            .move(oldPaths[index], newPaths[index]);
        movedPaths.add(index);
      }
    } catch (_) {
      for (final index in movedPaths.reversed) {
        await _client.storage
            .from(bucket)
            .move(newPaths[index], oldPaths[index]);
      }
      rethrow;
    }
    try {
      await _client
          .from('farm_documents')
          .update({
            'title': title.trim(),
            'description': description.trim(),
            'category': category,
            'storage_path': newPaths.first,
            'storage_paths': newPaths,
          })
          .eq('id', document.id);
    } catch (_) {
      for (final index in movedPaths.reversed) {
        await _client.storage
            .from(bucket)
            .move(newPaths[index], oldPaths[index]);
      }
      rethrow;
    }
  }

  Future<void> delete(FarmDocument document) async {
    await _client.storage.from(bucket).remove(document.storagePaths);
    await _client.from('farm_documents').delete().eq('id', document.id);
  }

  static String _storagePath(
    String farmId,
    String title,
    String extension, {
    required int pageNumber,
  }) {
    final stem = title
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final safeStem = stem.isEmpty ? 'dokumen-kebun' : stem;
    final timestamp = DateTime.now().microsecondsSinceEpoch;
    return '$farmId/$safeStem-$timestamp-page-${pageNumber.toString().padLeft(2, '0')}.$extension';
  }

  static bool _matchesSignature(String contentType, Uint8List bytes) {
    if (contentType == 'application/pdf') {
      return bytes.length >= 5 &&
          String.fromCharCodes(bytes.take(5)) == '%PDF-';
    }
    if (contentType == 'image/png') {
      return bytes.length >= 8 &&
          bytes[0] == 0x89 &&
          bytes[1] == 0x50 &&
          bytes[2] == 0x4e &&
          bytes[3] == 0x47 &&
          bytes[4] == 0x0d &&
          bytes[5] == 0x0a &&
          bytes[6] == 0x1a &&
          bytes[7] == 0x0a;
    }
    if (contentType == 'image/jpeg') {
      return bytes.length >= 3 &&
          bytes[0] == 0xff &&
          bytes[1] == 0xd8 &&
          bytes[2] == 0xff;
    }
    if (contentType == 'image/webp') {
      return bytes.length >= 12 &&
          String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
          String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP';
    }
    return false;
  }
}

class FarmDocumentUploadPage {
  const FarmDocumentUploadPage({
    required this.fileName,
    required this.contentType,
    required this.bytes,
  });

  final String fileName;
  final String contentType;
  final Uint8List bytes;
}
