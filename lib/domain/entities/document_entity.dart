import 'package:equatable/equatable.dart';

class SensitiveFinding extends Equatable {
  final String category; // e.g. Credit Card, SSN, API Key
  final int count;
  final List<String> samples;

  const SensitiveFinding({
    required this.category,
    required this.count,
    this.samples = const [],
  });

  factory SensitiveFinding.fromJson(Map<String, dynamic> json) {
    return SensitiveFinding(
      category: json['category'] as String? ?? 'Sensitive Data',
      count: json['count'] as int? ?? 1,
      samples:
          (json['samples'] as List?)?.map((e) => e.toString()).toList() ?? [],
    );
  }

  @override
  List<Object?> get props => [category, count, samples];
}

enum DocumentStatus { processing, ready, failed }

class DocumentEntity extends Equatable {
  final String id;
  final String name;
  final String fileType;
  final int sizeBytes;
  final int chunksCount;
  final DocumentStatus status;
  final String? errorMessage;
  final String? storageProvider;
  final String? storageUrl;
  final DateTime createdAt;

  const DocumentEntity({
    required this.id,
    required this.name,
    required this.fileType,
    required this.sizeBytes,
    required this.chunksCount,
    this.status = DocumentStatus.ready,
    this.errorMessage,
    this.storageProvider,
    this.storageUrl,
    required this.createdAt,
  });

  @override
  List<Object?> get props => [
        id,
        name,
        fileType,
        sizeBytes,
        chunksCount,
        status,
        errorMessage,
        storageProvider,
        storageUrl,
        createdAt,
      ];
}

class UploadedDocuments extends Equatable {
  final bool hasServerSummary;
  final int totalCount;
  final int pdfCount;
  final int docxCount;
  final int totalSizeBytes;
  final List<DocumentEntity> documents;

  const UploadedDocuments({
    this.hasServerSummary = true,
    required this.totalCount,
    required this.pdfCount,
    required this.docxCount,
    required this.totalSizeBytes,
    required this.documents,
  });

  @override
  List<Object?> get props => [
        hasServerSummary,
        totalCount,
        pdfCount,
        docxCount,
        totalSizeBytes,
        documents
      ];
}

class DocumentView {
  final DocumentEntity document;
  final String? viewUrl;
  final List<DocumentChunk> chunks;

  const DocumentView(
      {required this.document, this.viewUrl, required this.chunks});
}

class DocumentChunk {
  final int index;
  final int? pageNumber;
  final String content;

  const DocumentChunk(
      {required this.index, this.pageNumber, required this.content});
}
