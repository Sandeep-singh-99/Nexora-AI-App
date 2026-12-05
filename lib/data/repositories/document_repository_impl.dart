import 'package:cross_file/cross_file.dart';
import '../../domain/entities/document_entity.dart';
import '../../domain/repositories/document_repository.dart';
import '../datasources/remote_datasource.dart';

class DocumentRepositoryImpl implements DocumentRepository {
  final RemoteDataSource _remoteDataSource;

  DocumentRepositoryImpl(this._remoteDataSource);

  @override
  Future<List<DocumentEntity>> getDocuments() {
    return _remoteDataSource.getDocuments();
  }

  @override
  Future<UploadedDocuments> getUploads(
          {String? fileType,
          String? search,
          int limit = 100,
          int offset = 0}) =>
      _remoteDataSource.getUploads(
          fileType: fileType, search: search, limit: limit, offset: offset);

  @override
  Future<DocumentEntity> getDocument(String id) =>
      _remoteDataSource.getDocument(id);

  @override
  Future<DocumentView> viewDocument(String id) =>
      _remoteDataSource.viewDocument(id);

  @override
  Future<String> getDownloadUrl(String id) =>
      _remoteDataSource.getDocumentDownloadUrl(id);

  @override
  Future<DocumentEntity> uploadDocument({
    required XFile file,
    bool confirmSensitive = false,
  }) {
    return _remoteDataSource.uploadDocument(
      file: file,
      confirmSensitive: confirmSensitive,
    );
  }

  @override
  Future<void> deleteDocument(String id) {
    return _remoteDataSource.deleteDocument(id);
  }

  @override
  Future<DocumentEntity> ingestYoutube(String url) {
    return _remoteDataSource.ingestYoutube(url);
  }

  @override
  Future<String> queryDocument(
      {required String documentId, required String query}) {
    return _remoteDataSource.queryDocument(
        documentId: documentId, query: query);
  }
}
