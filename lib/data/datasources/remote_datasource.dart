import 'dart:async';
import 'package:cross_file/cross_file.dart';
import 'package:dio/dio.dart';
import '../../core/constants/api_constants.dart';
import '../../core/errors/exceptions.dart';
import '../../core/network/dio_client.dart';
import '../../core/network/sse_stream_reader.dart';
import '../../domain/entities/document_entity.dart';
import '../models/analytics_model.dart';
import '../models/conversation_model.dart';
import '../models/document_model.dart';
import '../models/memory_model.dart';
import '../models/message_model.dart';
import '../models/user_model.dart';

class RemoteDataSource {
  final DioClient _dioClient;

  RemoteDataSource(this._dioClient);

  // AUTH
  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _dioClient.post(
        ApiConstants.login,
        data: {'email': email, 'password': password},
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        if (response.data is Map) {
          return Map<String, dynamic>.from(response.data as Map);
        }
        return <String, dynamic>{};
      }
      throw AuthException(response.data?['detail'] ?? 'Login failed', statusCode: response.statusCode);
    } on DioException catch (e) {
      throw AuthException(e.response?.data?['detail'] ?? e.message ?? 'Login failed');
    }
  }

  Future<Map<String, dynamic>> register({
    required String email,
    required String username,
    required String password,
  }) async {
    try {
      final response = await _dioClient.post(
        ApiConstants.register,
        data: {'email': email, 'username': username, 'password': password},
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        if (response.data is Map) {
          return Map<String, dynamic>.from(response.data as Map);
        }
        return <String, dynamic>{};
      }
      throw AuthException(response.data?['detail'] ?? 'Registration failed', statusCode: response.statusCode);
    } on DioException catch (e) {
      throw AuthException(e.response?.data?['detail'] ?? e.message ?? 'Registration failed');
    }
  }

  Future<void> logout() async {
    try {
      await _dioClient.post(ApiConstants.logout);
    } catch (_) {}
  }

  Future<UserModel> getMe() async {
    final response = await _dioClient.get(ApiConstants.me);
    if (response.statusCode == 200 && response.data != null) {
      final map = response.data is Map
          ? Map<String, dynamic>.from(response.data as Map)
          : <String, dynamic>{};
      return UserModel.fromJson(map);
    }
    throw AuthException('Failed to fetch user profile');
  }

  Future<void> forgotPassword(String email) async {
    await _dioClient.post(ApiConstants.forgotPassword, data: {'email': email});
  }

  Future<void> resetPassword({required String token, required String newPassword}) async {
    await _dioClient.post(ApiConstants.resetPassword, data: {
      'token': token,
      'new_password': newPassword,
    });
  }

  // CONVERSATIONS
  Future<List<ConversationModel>> getConversations({int limit = 50, int offset = 0}) async {
    final response = await _dioClient.get(
      ApiConstants.conversations,
      queryParameters: {'limit': limit, 'offset': offset},
    );
    if (response.statusCode == 200) {
      final data = response.data;
      final List list = data is List ? data : (data['items'] ?? data['conversations'] ?? []);
      return list.map((e) => ConversationModel.fromJson(e as Map<String, dynamic>)).toList();
    }
    throw ServerException('Failed to load conversations', statusCode: response.statusCode);
  }

  Future<ConversationModel> createConversation({
    required String title,
    String? message,
    required String model,
    String? documentName,
  }) async {
    final response = await _dioClient.post(
      ApiConstants.conversations,
      data: {
        'title': title,
        if (message != null) 'message': message,
        'model': model,
        if (documentName != null) 'document_name': documentName,
      },
    );
    if (response.statusCode == 200 || response.statusCode == 201) {
      return ConversationModel.fromJson(response.data as Map<String, dynamic>);
    }
    throw ServerException('Failed to create conversation', statusCode: response.statusCode);
  }

  Future<String> generateTitle(
    String conversationId, {
    String? message,
    String? assistantResponse,
    String? documentName,
  }) async {
    final response = await _dioClient.post(
      ApiConstants.generateTitle(conversationId),
      data: {
        if (message != null && message.trim().isNotEmpty) 'message': message.trim(),
        if (assistantResponse != null && assistantResponse.trim().isNotEmpty)
          'assistant_response': assistantResponse.trim(),
        if (documentName != null && documentName.trim().isNotEmpty)
          'document_name': documentName.trim(),
      },
    );
    if (response.statusCode == 200) {
      return response.data['title'] as String? ?? 'Conversation';
    }
    return 'Conversation';
  }

  Future<ConversationModel> updateConversation({
    required String id,
    String? title,
    bool? isPinned,
    bool? isArchived,
    String? model,
  }) async {
    final response = await _dioClient.patch(
      ApiConstants.conversation(id),
      data: {
        if (title != null) 'title': title,
        if (isPinned != null) 'is_pinned': isPinned,
        if (isArchived != null) 'is_archived': isArchived,
        if (model != null) 'model': model,
      },
    );
    if (response.statusCode == 200) {
      return ConversationModel.fromJson(response.data as Map<String, dynamic>);
    }
    throw ServerException('Failed to update conversation', statusCode: response.statusCode);
  }

  Future<void> deleteConversation(String id) async {
    await _dioClient.delete(ApiConstants.conversation(id));
  }

  Future<void> bulkDeleteConversations() async {
    await _dioClient.delete(ApiConstants.conversations);
  }

  Future<List<MessageModel>> getMessages(String conversationId, {int limit = 100}) async {
    final response = await _dioClient.get(
      ApiConstants.conversationMessages(conversationId),
      queryParameters: {'limit': limit},
    );
    if (response.statusCode == 200) {
      final data = response.data;
      final List list = data is List ? data : (data['messages'] ?? data['items'] ?? []);
      return list.map((e) => MessageModel.fromJson(e as Map<String, dynamic>)).toList();
    }
    throw ServerException('Failed to load messages', statusCode: response.statusCode);
  }

  Future<MessageModel> addMessage({
    required String conversationId,
    required String content,
    required String role,
    Map<String, dynamic>? metadata,
  }) async {
    final response = await _dioClient.post(
      '${ApiConstants.conversationMessages(conversationId)}?role=$role',
      data: {
        'content': content,
        if (metadata != null) 'metadata': metadata,
      },
    );
    if (response.statusCode == 200 || response.statusCode == 201) {
      return MessageModel.fromJson(response.data as Map<String, dynamic>);
    }
    throw ServerException('Failed to add message', statusCode: response.statusCode);
  }

  // CHAT STREAM
  Stream<SseEvent> streamChat({
    required String conversationId,
    required String message,
    required String model,
    String? documentId,
    CancelToken? cancelToken,
  }) {
    return _dioClient.postStream(
      ApiConstants.chatStream,
      cancelToken: cancelToken,
      data: {
        'thread_id': conversationId,
        'conversation_id': conversationId,
        'message': message,
        'model': model,
        if (documentId != null) 'document_id': documentId,
      },
    );
  }

  // DOCUMENTS
  Future<List<DocumentModel>> getDocuments() async {
    final response = await _documentResponse(_dioClient.get(ApiConstants.documents), 'Could not load documents.');
    final data = response.data;
    return _documentList(data is List ? data : data['documents']);
  }

  Future<UploadedDocuments> getUploads({
    String? fileType,
    String? search,
    int limit = 100,
    int offset = 0,
  }) async {
    final Response<dynamic> response;
    try {
      response = await _documentResponse(
        _dioClient.get(ApiConstants.documentUploads, queryParameters: {
          if (fileType != null) 'file_type': fileType,
          if (search != null && search.isNotEmpty) 'search': search,
          'limit': limit,
          'offset': offset,
        }),
        'Could not load uploaded documents.',
      );
    } on ServerException catch (error) {
      // The older router can match /uploads as a document UUID and return 422.
      final detail = error.data;
      final matchedIdRoute = error.statusCode == 422 && detail is List && detail.any(
        (entry) => entry is Map && entry['loc'] is List &&
            (entry['loc'] as List).contains('document_id'),
      );
      if (error.statusCode != 404 && !matchedIdRoute) rethrow;
      final query = search?.trim().toLowerCase() ?? '';
      final items = (await getDocuments()).where((doc) {
        final type = doc.fileType.toLowerCase();
        return (type == 'pdf' || type == 'docx') && (fileType == null || type == fileType) &&
            doc.name.toLowerCase().contains(query);
      }).toList();
      return UploadedDocuments(
        hasServerSummary: false,
        totalCount: items.length,
        pdfCount: items.where((doc) => doc.fileType == 'pdf').length,
        docxCount: items.where((doc) => doc.fileType == 'docx').length,
        totalSizeBytes: items.fold(0, (sum, doc) => sum + doc.sizeBytes),
        documents: items.skip(offset).take(limit).toList(),
      );
    }
    final data = response.data as Map<String, dynamic>;
    return UploadedDocuments(
      totalCount: data['total_count'] as int,
      pdfCount: data['pdf_count'] as int,
      docxCount: data['docx_count'] as int,
      totalSizeBytes: data['total_size_bytes'] as int,
      documents: _documentList(data['documents']),
    );
  }

  List<DocumentModel> _documentList(Object? data) => (data as List)
      .map((entry) => DocumentModel.fromJson(entry as Map<String, dynamic>))
      .toList();

  Future<DocumentModel> getDocument(String id) async {
    final response = await _documentResponse(
      _dioClient.get(ApiConstants.document(id)), 'Could not check document status.',
    );
    return DocumentModel.fromJson(response.data as Map<String, dynamic>);
  }

  Future<DocumentView> viewDocument(String id) async {
    final Response<dynamic> response;
    try {
      response = await _documentResponse(
        _dioClient.get(ApiConstants.documentView(id)), 'Could not open the document preview.',
      );
    } on ServerException catch (error) {
      if (error.statusCode != 404 || error.message != 'Not Found') rethrow;
      return DocumentView(document: await getDocument(id), chunks: const []);
    }
    final data = response.data as Map<String, dynamic>;
    return DocumentView(
      document: DocumentModel.fromJson(data['document'] as Map<String, dynamic>),
      viewUrl: data['view_url'] as String?,
      chunks: (data['chunks'] as List? ?? const []).map((entry) {
        final chunk = entry as Map<String, dynamic>;
        return DocumentChunk(
          index: chunk['chunk_index'] as int,
          pageNumber: chunk['page_number'] as int?,
          content: chunk['content'] as String,
        );
      }).toList(),
    );
  }

  Future<String> getDocumentDownloadUrl(String id) async {
    final response = await _documentResponse(
      _dioClient.get(ApiConstants.documentDownload(id)), 'Could not download the original file.',
    );
    final url = response.data['download_url'] as String?;
    if (url == null || url.isEmpty) throw ServerException('No download link is available.');
    return url;
  }

  Future<DocumentModel> uploadDocument({
    required XFile file,
    bool confirmSensitive = false,
  }) async {
    final fileName = file.name;
    final lowerName = fileName.toLowerCase();
    if (!lowerName.endsWith('.pdf') && !lowerName.endsWith('.docx')) {
      throw ServerException('Choose a PDF or DOCX file.');
    }
    final size = await file.length();
    if (size == 0 || size > 50 * 1024 * 1024) {
      throw ServerException('Choose a non-empty file no larger than 50 MB.');
    }
    final formData = FormData.fromMap({
      'file': MultipartFile.fromStream(file.openRead, size, filename: fileName),
      if (confirmSensitive) 'confirm_sensitive': 'true',
    });
    final response = await _documentResponse(
      _dioClient.post(ApiConstants.documentUpload, data: formData), 'Upload failed.',
    );
    return DocumentModel.fromJson(
      response.data as Map<String, dynamic>,
      accepted: response.statusCode == 202,
    );
  }

  Future<void> deleteDocument(String id) async {
    await _documentResponse(
      _dioClient.delete(ApiConstants.document(id)), 'Could not delete the document.',
    );
  }

  Future<DocumentModel> ingestYoutube(String url) async {
    final response = await _documentResponse(
      _dioClient.post(ApiConstants.documentYoutube, data: {'url': url}),
      'Could not ingest the YouTube transcript.',
    );
    return DocumentModel.fromJson(response.data as Map<String, dynamic>);
  }

  Future<String> queryDocument({required String documentId, required String query}) async {
    final response = await _documentResponse(
      _dioClient.post(ApiConstants.documentQuery, data: {'document_id': documentId, 'query': query}),
      'Could not answer the document question.',
    );
    return response.data['answer'] as String;
  }

  Future<Response<dynamic>> _documentResponse(Future<Response<dynamic>> request, String fallback) async {
    final Response<dynamic> response;
    try {
      response = await request;
    } on DioException catch (error) {
      throw _documentError(error.response, fallback);
    }
    final status = response.statusCode ?? 0;
    if (status < 200 || status >= 300) throw _documentError(response, fallback);
    return response;
  }

  Exception _documentError(Response<dynamic>? response, String fallback) {
    final body = response?.data;
    final detail = body is Map ? body['detail'] ?? body : null;
    final code = detail is Map ? detail['error_code'] ?? detail['code'] ?? detail['error'] : null;
    final rawMessage = detail is Map ? detail['message'] : detail;
    final status = response?.statusCode;

    if (status == 409 && code == 'SENSITIVE_DATA_DETECTED' && detail is Map) {
      return SensitiveDataException(
        rawMessage is String ? rawMessage : 'Sensitive data detected in this document.',
        piiDetails: Map<String, dynamic>.from(detail),
      );
    }
    if (status == 429 && code == 'GEMINI_QUOTA_EXCEEDED') {
      return QuotaExceededException(
        rawMessage is String ? rawMessage : 'Gemini embedding quota exceeded. Try again later.',
      );
    }
    return ServerException(rawMessage is String ? rawMessage : fallback, statusCode: status, data: detail);
  }

  // MEMORY
  Future<List<MemoryModel>> getMemories({String? category, String? query}) async {
    final response = await _dioClient.get(
      ApiConstants.memory,
      queryParameters: {
        if (category != null) 'category': category,
        if (query != null) 'q': query,
      },
    );
    if (response.statusCode == 200) {
      final data = response.data;
      final List list = data is List ? data : (data['memories'] ?? []);
      return list.map((e) => MemoryModel.fromJson(e as Map<String, dynamic>)).toList();
    }
    throw ServerException('Failed to load memories');
  }

  Future<MemoryModel> createMemory({required String content, required String category}) async {
    final response = await _dioClient.post(
      ApiConstants.memory,
      data: {'content': content, 'category': category},
    );
    return MemoryModel.fromJson(response.data as Map<String, dynamic>);
  }

  Future<MemoryModel> updateMemory({required String id, required String content, required String category}) async {
    final response = await _dioClient.patch(
      ApiConstants.memoryItem(id),
      data: {'content': content, 'category': category},
    );
    return MemoryModel.fromJson(response.data as Map<String, dynamic>);
  }

  Future<void> deleteMemory(String id) async {
    await _dioClient.delete(ApiConstants.memoryItem(id));
  }

  Future<KnowledgeGraphModel> getKnowledgeGraph() async {
    final response = await _dioClient.get(ApiConstants.memoryGraph);
    if (response.statusCode == 200) {
      return KnowledgeGraphModel.fromJson(response.data as Map<String, dynamic>);
    }
    throw ServerException('Failed to load knowledge graph');
  }

  // ANALYTICS
  Future<AnalyticsModel> getAnalytics({String timeframe = 'week'}) async {
    final response = await _dioClient.get(
      ApiConstants.analytics,
      queryParameters: {'timeframe': timeframe},
    );
    if (response.statusCode == 200) {
      return AnalyticsModel.fromJson(response.data as Map<String, dynamic>);
    }
    throw ServerException('Failed to load analytics');
  }
}
