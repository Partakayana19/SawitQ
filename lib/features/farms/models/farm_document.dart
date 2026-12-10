class FarmDocument {
  const FarmDocument({
    required this.id,
    required this.farmId,
    required this.title,
    required this.description,
    required this.category,
    required this.storagePath,
    required this.storagePaths,
    required this.pageContentTypes,
    required this.pageFileSizes,
    required this.contentType,
    required this.fileSize,
    required this.createdAt,
  });

  final String id;
  final String farmId;
  final String title;
  final String description;
  final String category;
  final String storagePath;
  final List<String> storagePaths;
  final List<String> pageContentTypes;
  final List<int> pageFileSizes;
  final String contentType;
  final int fileSize;
  final DateTime createdAt;

  bool get isImage => contentType.startsWith('image/');
  bool get isPdf => contentType == 'application/pdf';
  bool get hasMultiplePages => storagePaths.length > 1;

  String get fileExtension => switch (contentType) {
    'application/pdf' => 'pdf',
    'image/jpeg' => 'jpg',
    'image/png' => 'png',
    'image/webp' => 'webp',
    _ => 'bin',
  };

  String extensionForPage(int index) => switch (pageContentTypes[index]) {
    'application/pdf' => 'pdf',
    'image/jpeg' => 'jpg',
    'image/png' => 'png',
    'image/webp' => 'webp',
    _ => 'bin',
  };

  String get categoryLabel => switch (category) {
    'land_title' => 'Surat tanah',
    'receipt' => 'Kwitansi',
    'purchase' => 'Pembelian',
    _ => 'Lainnya',
  };

  factory FarmDocument.fromMap(Map<String, dynamic> map) => FarmDocument(
    id: map['id'] as String,
    farmId: map['farm_id'] as String,
    title: map['title'] as String,
    description: map['description'] as String? ?? 'Tanpa keterangan',
    category: map['category'] as String,
    storagePath: map['storage_path'] as String,
    storagePaths:
        (map['storage_paths'] as List<dynamic>?)
            ?.whereType<String>()
            .toList() ??
        [map['storage_path'] as String],
    pageContentTypes:
        (map['page_content_types'] as List<dynamic>?)
            ?.whereType<String>()
            .toList() ??
        [map['content_type'] as String],
    pageFileSizes:
        (map['page_file_sizes'] as List<dynamic>?)
            ?.whereType<num>()
            .map((size) => size.toInt())
            .toList() ??
        [(map['file_size'] as num).toInt()],
    contentType: map['content_type'] as String,
    fileSize: (map['file_size'] as num).toInt(),
    createdAt: DateTime.parse(map['created_at'] as String),
  );
}
