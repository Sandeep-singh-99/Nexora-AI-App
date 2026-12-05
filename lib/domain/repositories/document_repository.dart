import 'package:cross_file/cross_file.dart';
import '../entities/document_entity.dart';

abstract class DocumentRepository {
  Future<List<DocumentEntity>> getDocuments();
  Future<UploadedDocuments> getUploads(
      {String? fileType, String? search, int limit = 100, int offset = 0});
  Future<DocumentEntity> getDocument(String id);
  Future<DocumentView> viewDocument(String id);
  Future<String> getDownloadUrl(String id);
  Future<DocumentEntity> uploadDocument({
    required XFile file,
    bool confirmSensitive = false,
  });
  Future<void> deleteDocument(String id);
  Future<DocumentEntity> ingestYoutube(String url);
  Future<String> queryDocument(
      {required String documentId, required String query});
}
