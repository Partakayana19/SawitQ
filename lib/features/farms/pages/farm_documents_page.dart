import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../theme/sawitq_theme.dart';
import '../data/farm_document_repository.dart';
import '../models/farm_document.dart';
import '../models/palm_farm.dart';

class FarmDocumentsPage extends StatefulWidget {
  const FarmDocumentsPage({required this.farm, super.key});

  final PalmFarm farm;

  @override
  State<FarmDocumentsPage> createState() => _FarmDocumentsPageState();
}

class _FarmDocumentsPageState extends State<FarmDocumentsPage> {
  late final FarmDocumentRepository _repository;
  late Future<List<FarmDocument>> _documents;
  bool _isUploading = false;
  int _uploadProgress = 0;
  int _uploadTotal = 0;

  @override
  void initState() {
    super.initState();
    _repository = FarmDocumentRepository(Supabase.instance.client);
    _documents = _repository.fetchForFarm(widget.farm.id);
  }

  void _reload() {
    setState(() {
      _documents = _repository.fetchForFarm(widget.farm.id);
    });
  }

  Future<void> _upload() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
      allowMultiple: true,
      withData: true,
    );
    final files = picked?.files;
    if (files == null || files.isEmpty) return;
    if (files.length > FarmDocumentRepository.maxPagesPerDocument) {
      _message(
        'Maksimal ${FarmDocumentRepository.maxPagesPerDocument} halaman gambar per dokumen.',
      );
      return;
    }

    final contentTypes = files.map(_contentTypeFor).toList();
    if (contentTypes.any((type) => type == null)) {
      _message('Format yang didukung: PDF, JPG, PNG, atau WebP.');
      return;
    }
    if (files.length > 1 &&
        contentTypes.any((type) => type == 'application/pdf')) {
      _message('Pilih satu PDF atau beberapa gambar sekaligus.');
      return;
    }
    if (files.any(
      (file) => file.size > FarmDocumentRepository.maxFileSizeBytes,
    )) {
      _message('Ukuran setiap file maksimal 15 MB.');
      return;
    }
    if (!mounted) return;
    final metadata = await showDialog<_UploadMetadata>(
      context: context,
      builder: (context) => _DocumentMetadataDialog(
        initialTitle: null,
        initialDescription: '',
        initialCategory: 'other',
        farmName: widget.farm.name,
      ),
    );
    if (metadata == null || !mounted) return;

    setState(() {
      _isUploading = true;
      _uploadProgress = 0;
      _uploadTotal = files.length;
    });
    try {
      final pages = <FarmDocumentUploadPage>[];
      for (var index = 0; index < files.length; index++) {
        final file = files[index];
        final bytes = await _readFileBytes(file);
        if (bytes == null) {
          throw StateError('File ${file.name} tidak dapat dibaca.');
        }
        pages.add(
          FarmDocumentUploadPage(
            fileName: file.name,
            contentType: contentTypes[index]!,
            bytes: bytes,
          ),
        );
      }
      await _repository.uploadPages(
        farmId: widget.farm.id,
        title: metadata.title,
        description: metadata.description,
        category: metadata.category,
        pages: pages,
        onPageUploaded: (uploaded) {
          if (mounted) setState(() => _uploadProgress = uploaded);
        },
      );
      if (!mounted) return;
      setState(() {
        _isUploading = false;
        _documents = _repository.fetchForFarm(widget.farm.id);
      });
      _message(
        files.length == 1
            ? 'Dokumen berhasil disimpan secara privat.'
            : '${files.length} halaman gambar berhasil disimpan sebagai satu dokumen.',
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _isUploading = false);
      _message('Unggah dokumen gagal: $error');
    }
  }

  String? _contentTypeFor(PlatformFile file) =>
      switch ((file.extension ?? '').toLowerCase()) {
        'pdf' => 'application/pdf',
        'jpg' || 'jpeg' => 'image/jpeg',
        'png' => 'image/png',
        'webp' => 'image/webp',
        _ => null,
      };

  Future<Uint8List?> _readFileBytes(PlatformFile file) async {
    if (file.bytes != null) return file.bytes;
    final stream = file.readStream;
    if (stream == null) return null;
    return Uint8List.fromList(await stream.expand((chunk) => chunk).toList());
  }

  Future<void> _open(FarmDocument document) async {
    try {
      final urls = await Future.wait(
        document.storagePaths.map(_repository.createSignedUrl),
      );
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => _FarmDocumentViewer(
            document: document,
            signedUrls: urls,
            onExport: () => _export(document),
          ),
        ),
      );
    } catch (error) {
      if (mounted) _message('Dokumen tidak dapat dibuka: $error');
    }
  }

  Future<void> _export(FarmDocument document) async {
    try {
      final bytes = await Future.wait(
        document.storagePaths.map(_repository.download),
      );
      final fileNames = [
        for (var index = 0; index < document.storagePaths.length; index++)
          document.storagePaths.length == 1
              ? '${_safeExportStem(document.title)}.${document.extensionForPage(index)}'
              : '${_safeExportStem(document.title)}_halaman_${index + 1}.${document.extensionForPage(index)}',
      ];
      await SharePlus.instance.share(
        ShareParams(
          files: [
            for (var index = 0; index < bytes.length; index++)
              XFile.fromData(
                bytes[index],
                mimeType: document.pageContentTypes[index],
                name: fileNames[index],
              ),
          ],
          fileNameOverrides: fileNames,
          subject: document.title,
          text: 'Dokumen kebun ${widget.farm.name}',
          downloadFallbackEnabled: true,
        ),
      );
    } catch (error) {
      if (mounted) _message('Dokumen gagal diekspor: $error');
    }
  }

  String _safeExportStem(String title) => title
      .trim()
      .replaceAll(RegExp(r'[\\/:*?"<>|]+'), '-')
      .replaceAll(RegExp(r'\s+'), ' ');

  Future<void> _delete(FarmDocument document) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus dokumen?'),
        content: Text('“${document.title}” akan dihapus permanen.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _repository.delete(document);
      if (!mounted) return;
      setState(() {
        _documents = _documents.then(
          (documents) =>
              documents.where((item) => item.id != document.id).toList(),
        );
      });
      _message('Keterangan dokumen berhasil dihapus.');
    } catch (error) {
      if (mounted) _message('Dokumen gagal dihapus: $error');
    }
  }

  Future<void> _editMetadata(FarmDocument document) async {
    final metadata = await showDialog<_UploadMetadata>(
      context: context,
      builder: (context) => _DocumentMetadataDialog(
        initialTitle: document.title,
        initialDescription: document.description == 'Tanpa keterangan'
            ? ''
            : document.description,
        initialCategory: document.category,
        farmName: widget.farm.name,
        isEditing: true,
      ),
    );
    if (metadata == null) return;
    try {
      await _repository.updateMetadata(
        document: document,
        title: metadata.title,
        description: metadata.description,
        category: metadata.category,
      );
      if (mounted) {
        _reload();
        _message('Informasi dokumen berhasil diperbarui.');
      }
    } catch (error) {
      if (mounted) _message('Dokumen gagal diperbarui: $error');
    }
  }

  void _message(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Dokumen kebun')),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: _isUploading ? null : _upload,
      icon: _isUploading
          ? const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
          : const Icon(Icons.upload_file_rounded),
      label: Text(
        _isUploading && _uploadTotal > 1
            ? 'Mengunggah $_uploadProgress/$_uploadTotal'
            : _isUploading
            ? 'Mengunggah...'
            : 'Tambah dokumen',
      ),
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: FutureBuilder<List<FarmDocument>>(
          future: _documents,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return _EmptyDocuments(
                title: 'Dokumen belum dapat dimuat',
                subtitle:
                    'Pastikan migration dokumen sudah diterapkan, lalu coba lagi.',
                action: TextButton.icon(
                  onPressed: _reload,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Coba lagi'),
                ),
              );
            }
            final documents = snapshot.data ?? [];
            if (documents.isEmpty) {
              return _EmptyDocuments(
                title: 'Arsip kebun masih kosong',
                subtitle:
                    'Simpan surat tanah, kwitansi, atau dokumen pembelian secara privat. Pilih beberapa gambar sekaligus untuk dokumen multi-halaman dengan tombol Tambah dokumen di atas.',
              );
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 100),
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: SawitQColors.paleGreen,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      const CircleAvatar(
                        backgroundColor: Colors.white,
                        child: Icon(
                          Icons.lock_outline_rounded,
                          color: SawitQColors.forest,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Arsip privat',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: SawitQColors.forest,
                              ),
                            ),
                            Text(
                              '${documents.length} dokumen • hanya pemilik kebun yang dapat membuka',
                              style: const TextStyle(fontSize: 11, height: 1.4),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                for (final document in documents)
                  Card(
                    margin: const EdgeInsets.only(bottom: 9),
                    child: ListTile(
                      onTap: () => _open(document),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      leading: CircleAvatar(
                        backgroundColor: document.isPdf
                            ? const Color(0xFFFFE9DF)
                            : SawitQColors.paleGreen,
                        child: Icon(
                          document.isPdf
                              ? Icons.picture_as_pdf_rounded
                              : Icons.image_outlined,
                          color: document.isPdf
                              ? SawitQColors.orangeDark
                              : SawitQColors.forest,
                        ),
                      ),
                      title: Text(
                        document.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            document.description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11, height: 1.3),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${document.categoryLabel}${document.hasMultiplePages ? ' • ${document.storagePaths.length} halaman' : ''} • ${_fileSize(document.fileSize)} • ${_date(document.createdAt)}',
                            style: const TextStyle(fontSize: 10),
                          ),
                        ],
                      ),
                      trailing: PopupMenuButton<String>(
                        onSelected: (value) {
                          if (value == 'open') _open(document);
                          if (value == 'edit') _editMetadata(document);
                          if (value == 'export') _export(document);
                          if (value == 'delete') _delete(document);
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: 'open',
                            child: Text('Buka dokumen'),
                          ),
                          PopupMenuItem(
                            value: 'edit',
                            child: Text('Edit nama/keterangan'),
                          ),
                          PopupMenuItem(
                            value: 'export',
                            child: Text('Ekspor gambar/PDF'),
                          ),
                          PopupMenuItem(value: 'delete', child: Text('Hapus')),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    ),
  );

  String _fileSize(int bytes) => bytes >= 1024 * 1024
      ? '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB'
      : '${(bytes / 1024).ceil()} KB';

  String _date(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
}

class _EmptyDocuments extends StatelessWidget {
  const _EmptyDocuments({
    required this.title,
    required this.subtitle,
    this.action,
  });

  final String title;
  final String subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(30),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircleAvatar(
            radius: 34,
            backgroundColor: SawitQColors.paleGreen,
            child: Icon(
              Icons.folder_open_rounded,
              size: 32,
              color: SawitQColors.forest,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          const SizedBox(height: 7),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              height: 1.5,
              color: Colors.black54,
            ),
          ),
          if (action != null) ...[const SizedBox(height: 14), action!],
        ],
      ),
    ),
  );
}

class _UploadMetadata {
  const _UploadMetadata(this.title, this.description, this.category);
  final String title;
  final String description;
  final String category;
}

class _DocumentMetadataDialog extends StatefulWidget {
  const _DocumentMetadataDialog({
    required this.initialTitle,
    required this.initialDescription,
    required this.initialCategory,
    required this.farmName,
    this.isEditing = false,
  });

  final String? initialTitle;
  final String initialDescription;
  final String initialCategory;
  final String farmName;
  final bool isEditing;

  @override
  State<_DocumentMetadataDialog> createState() =>
      _DocumentMetadataDialogState();
}

class _DocumentMetadataDialogState extends State<_DocumentMetadataDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  String _category = 'other';
  bool _showValidationError = false;
  bool _hasManuallyEditedTitle = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(
      text: widget.initialTitle ?? _generatedTitle(widget.initialCategory),
    );
    _descriptionController = TextEditingController(
      text: widget.initialDescription,
    );
    _category = widget.initialCategory;
  }

  String _generatedTitle(String category) {
    final type = switch (category) {
      'land_title' => 'Surat Tanah',
      'receipt' => 'Kwitansi',
      'purchase' => 'Dokumen Pembelian',
      _ => 'Dokumen',
    };
    final title = '$type Kebun Sawit ${widget.farmName}';
    return title.length <= 120 ? title : title.substring(0, 120).trimRight();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.isEditing ? 'Edit dokumen' : 'Simpan ke arsip kebun'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _titleController,
          maxLength: 120,
          onChanged: (_) => _hasManuallyEditedTitle = true,
          decoration: InputDecoration(
            labelText: 'Nama dokumen',
            errorText:
                _showValidationError && _titleController.text.trim().isEmpty
                ? 'Nama dokumen wajib diisi.'
                : null,
          ),
        ),
        if (!widget.isEditing) ...[
          const SizedBox(height: 8),
          const Text(
            'Pilih beberapa gambar untuk surat multi-halaman. Setiap gambar akan disimpan sebagai halaman dokumen bernomor.',
            style: TextStyle(fontSize: 11, color: Colors.black54),
          ),
        ],
        const SizedBox(height: 8),
        TextField(
          controller: _descriptionController,
          maxLength: 500,
          minLines: 2,
          maxLines: 4,
          decoration: InputDecoration(
            labelText: 'Keterangan dokumen',
            hintText: 'Contoh: Kwitansi pembelian pupuk untuk Blok A',
            alignLabelWithHint: true,
            errorText:
                _showValidationError &&
                    _descriptionController.text.trim().isEmpty
                ? 'Keterangan wajib diisi.'
                : null,
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: _category,
          decoration: const InputDecoration(labelText: 'Kategori'),
          items: const [
            DropdownMenuItem(value: 'land_title', child: Text('Surat tanah')),
            DropdownMenuItem(value: 'receipt', child: Text('Kwitansi')),
            DropdownMenuItem(value: 'purchase', child: Text('Pembelian')),
            DropdownMenuItem(value: 'other', child: Text('Lainnya')),
          ],
          onChanged: (value) {
            if (value != null) {
              setState(() {
                _category = value;
                if (!widget.isEditing && !_hasManuallyEditedTitle) {
                  _titleController.text = _generatedTitle(value);
                }
              });
            }
          },
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(
        onPressed: () {
          final title = _titleController.text.trim();
          final description = _descriptionController.text.trim();
          if (title.isEmpty || description.isEmpty) {
            setState(() => _showValidationError = true);
            return;
          }
          Navigator.pop(
            context,
            _UploadMetadata(title, description, _category),
          );
        },
        child: Text(widget.isEditing ? 'Simpan perubahan' : 'Lanjutkan'),
      ),
    ],
  );
}

class _FarmDocumentViewer extends StatefulWidget {
  const _FarmDocumentViewer({
    required this.document,
    required this.signedUrls,
    required this.onExport,
  });

  final FarmDocument document;
  final List<String> signedUrls;
  final VoidCallback onExport;

  @override
  State<_FarmDocumentViewer> createState() => _FarmDocumentViewerState();
}

class _FarmDocumentViewerState extends State<_FarmDocumentViewer> {
  late final PageController _pageController;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _animateToPage(int page) {
    _pageController.animateToPage(
      page,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.document.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      actions: [
        IconButton(
          tooltip: 'Ekspor gambar/PDF',
          onPressed: widget.onExport,
          icon: const Icon(Icons.download_outlined),
        ),
      ],
    ),
    body: Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF5F8F5), Color(0xFFEAF1EB)],
        ),
      ),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x120E3B2C),
                  blurRadius: 18,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.document.categoryLabel.toUpperCase(),
                  style: const TextStyle(
                    color: SawitQColors.forest,
                    fontSize: 10,
                    letterSpacing: 1.1,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  widget.document.description,
                  style: const TextStyle(height: 1.4, fontSize: 13),
                ),
              ],
            ),
          ),
          Expanded(
            child: widget.document.isPdf
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(22),
                      child: PdfViewer.uri(Uri.parse(widget.signedUrls.single)),
                    ),
                  )
                : Column(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(24),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.72),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.9),
                                ),
                                borderRadius: BorderRadius.circular(24),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x160E3B2C),
                                    blurRadius: 22,
                                    offset: Offset(0, 8),
                                  ),
                                ],
                              ),
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  PageView.builder(
                                    controller: _pageController,
                                    physics: const PageScrollPhysics(
                                      parent: BouncingScrollPhysics(),
                                    ),
                                    itemCount: widget.signedUrls.length,
                                    onPageChanged: (page) =>
                                        setState(() => _currentPage = page),
                                    itemBuilder: (context, index) => Padding(
                                      padding: const EdgeInsets.all(14),
                                      child: InteractiveViewer(
                                        minScale: 0.7,
                                        maxScale: 5,
                                        child: Image.network(
                                          widget.signedUrls[index],
                                          width: double.infinity,
                                          height: double.infinity,
                                          fit: BoxFit.contain,
                                          loadingBuilder:
                                              (
                                                context,
                                                child,
                                                progress,
                                              ) => progress == null
                                              ? child
                                              : const Center(
                                                  child:
                                                      CircularProgressIndicator(),
                                                ),
                                          errorBuilder:
                                              (
                                                context,
                                                error,
                                                stackTrace,
                                              ) => const Center(
                                                child: Text(
                                                  'Gambar tidak dapat dimuat.',
                                                ),
                                              ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (widget.signedUrls.length > 1) ...[
                                    Positioned(
                                      top: 14,
                                      right: 14,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 7,
                                        ),
                                        decoration: BoxDecoration(
                                          color: SawitQColors.forest.withValues(
                                            alpha: 0.9,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            20,
                                          ),
                                        ),
                                        child: Text(
                                          '${_currentPage + 1} / ${widget.signedUrls.length}',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ),
                                    Positioned(
                                      left: 12,
                                      child: IconButton.filledTonal(
                                        tooltip: 'Halaman sebelumnya',
                                        onPressed: _currentPage == 0
                                            ? null
                                            : () => _animateToPage(
                                                _currentPage - 1,
                                              ),
                                        icon: const Icon(
                                          Icons.chevron_left_rounded,
                                        ),
                                      ),
                                    ),
                                    Positioned(
                                      right: 12,
                                      child: IconButton.filledTonal(
                                        tooltip: 'Halaman berikutnya',
                                        onPressed:
                                            _currentPage ==
                                                widget.signedUrls.length - 1
                                            ? null
                                            : () => _animateToPage(
                                                _currentPage + 1,
                                              ),
                                        icon: const Icon(
                                          Icons.chevron_right_rounded,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (widget.signedUrls.length > 1)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 12, 12, 18),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Geser ke kiri atau kanan untuk melihat halaman',
                                style: TextStyle(
                                  color: SawitQColors.forest.withValues(
                                    alpha: 0.72,
                                  ),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 9),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  for (
                                    var index = 0;
                                    index < widget.signedUrls.length;
                                    index++
                                  )
                                    Semantics(
                                      button: true,
                                      label: 'Buka halaman ${index + 1}',
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(12),
                                        onTap: () => _animateToPage(index),
                                        child: Padding(
                                          padding: const EdgeInsets.all(5),
                                          child: AnimatedContainer(
                                            duration: const Duration(
                                              milliseconds: 280,
                                            ),
                                            curve: Curves.easeOutCubic,
                                            width: _currentPage == index
                                                ? 24
                                                : 8,
                                            height: 8,
                                            decoration: BoxDecoration(
                                              color: _currentPage == index
                                                  ? SawitQColors.forest
                                                  : SawitQColors.forest
                                                        .withValues(
                                                          alpha: 0.25,
                                                        ),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        )
                      else
                        const SizedBox(height: 18),
                    ],
                  ),
          ),
        ],
      ),
    ),
  );
}
