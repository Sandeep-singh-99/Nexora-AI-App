import '../../domain/entities/document_entity.dart';

class DocumentModel extends DocumentEntity {
  const DocumentModel({
    required super.id,
    required super.name,
    required super.fileType,
    required super.sizeBytes,
    required super.chunksCount,
    super.status,
    super.errorMessage,
    super.storageProvider,
    super.storageUrl,
    required super.createdAt,
  });

  factory DocumentModel.fromJson(Map<String, dynamic> json,
      {bool accepted = false}) {
    final id = (json['id'] ?? json['document_id'])?.toString();
    if (id == null || id.isEmpty) {
      throw const FormatException('Document ID is missing');
    }
    return DocumentModel(
      id: id,
      name:
          json['name'] as String? ?? json['filename'] as String? ?? 'Untitled',
      fileType: json['file_type'] as String? ?? 'pdf',
      sizeBytes: (json['file_size_bytes'] ?? json['size_bytes'] ?? json['size'])
              as int? ??
          0,
      chunksCount: (json['total_chunks'] ?? json['chunks_count']) as int? ?? 0,
      status: switch (json['status']) {
        'ready' => DocumentStatus.ready,
        'failed' => DocumentStatus.failed,
        null when !accepted && json['is_processed'] != false =>
          DocumentStatus.ready,
        _ => DocumentStatus.processing,
      },
      errorMessage: json['error_message'] as String?,
      storageProvider: json['storage_provider'] as String?,
      storageUrl: json['storage_url'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'file_type': fileType,
      'file_size_bytes': sizeBytes,
      'total_chunks': chunksCount,
      'status': status.name,
      'error_message': errorMessage,
      'storage_provider': storageProvider,
      'storage_url': storageUrl,
      'created_at': createdAt.toIso8601String(),
    };
  }
}
