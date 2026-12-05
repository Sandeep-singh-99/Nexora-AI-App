import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora_ai_app/core/errors/exceptions.dart';
import 'package:nexora_ai_app/core/network/dio_client.dart';
import 'package:nexora_ai_app/core/security/secure_storage_service.dart';
import 'package:nexora_ai_app/data/datasources/remote_datasource.dart';
import 'package:nexora_ai_app/data/models/analytics_model.dart';
import 'package:nexora_ai_app/data/models/message_model.dart';
import 'package:nexora_ai_app/domain/entities/document_entity.dart';

class _Storage extends Fake implements SecureStorageService {
  @override
  String getBaseUrl() => 'https://example.test/api/v1';
}

void main() {
  final document = <String, dynamic>{
    'id': 'doc-1',
    'filename': 'notes.pdf',
    'file_type': 'pdf',
    'file_size_bytes': 2048,
    'total_pages': 1,
    'total_chunks': 2,
    'created_at': '2026-12-05T10:00:00Z',
    'storage_provider': 'cloudinary',
    'storage_url': 'https://example.test/original.pdf',
  };

  RemoteDataSource fakeServer(
    Response<dynamic> Function(RequestOptions) respond,
  ) {
    final client = DioClient(_Storage());
    addTearDown(client.dio.close);
    client.dio.interceptors.clear();
    client.dio.interceptors.add(
      InterceptorsWrapper(onRequest: (options, handler) {
        handler.resolve(respond(options));
      }),
    );
    return RemoteDataSource(client);
  }

  test('upload maps nested guardrails and sends confirmation only on retry',
      () async {
    var attempts = 0;
    final remote = fakeServer((request) {
      expect(request.path, '/documents/upload');
      final form = request.data as FormData;
      expect(form.files.single.value.filename, 'notes.pdf');
      if (attempts++ == 0) {
        expect(form.fields, isEmpty);
        return Response(
          requestOptions: request,
          statusCode: 409,
          data: {
            'detail': {
              'error_code': 'SENSITIVE_DATA_DETECTED',
              'message': 'Confirm the flagged data.',
              'filename': 'notes.pdf',
              'findings': [
                {'category': 'Personal data', 'count': 1}
              ],
            },
          },
        );
      }
      expect(form.fields.single.value, 'true');
      return Response(
        requestOptions: request,
        statusCode: 202,
        data: {...document, 'status': 'processing'},
      );
    });
    final file =
        XFile.fromData(Uint8List(16), path: 'notes.pdf', name: 'notes.pdf');
    await expectLater(
      remote.uploadDocument(file: file),
      throwsA(isA<SensitiveDataException>().having(
          (error) => error.piiDetails['filename'], 'filename', 'notes.pdf')),
    );
    final uploaded =
        await remote.uploadDocument(file: file, confirmSensitive: true);
    expect(uploaded.status, DocumentStatus.processing);
    expect(uploaded.sizeBytes, 2048);
    expect(uploaded.chunksCount, 2);
    expect(uploaded.storageProvider, 'cloudinary');
  });

  test(
      'uploads, status, preview chunks and signed download parse server fields',
      () async {
    final remote = fakeServer((request) {
      final data = switch (request.path) {
        '/documents/uploads' => {
            'total_count': 4,
            'pdf_count': 4,
            'docx_count': 0,
            'total_size_bytes': 8192,
            'documents': [document],
          },
        '/documents/doc-1' => {
            ...document,
            'status': 'failed',
            'error_message': 'Indexing failed'
          },
        '/documents/doc-1/view' => {
            'document': document,
            'view_url': 'https://example.test/view',
            'chunks': [
              {'chunk_index': 0, 'page_number': 1, 'content': 'First'},
              {'chunk_index': 1, 'page_number': 1, 'content': 'Second'},
            ],
          },
        '/documents/doc-1/download' => {
            'download_url': 'https://example.test/download'
          },
        _ => throw StateError('Unexpected route'),
      };
      if (request.path == '/documents/uploads') {
        expect(request.queryParameters,
            {'file_type': 'pdf', 'search': 'notes', 'limit': 2, 'offset': 2});
      }
      return Response(requestOptions: request, statusCode: 200, data: data);
    });

    final page = await remote.getUploads(
        fileType: 'pdf', search: 'notes', limit: 2, offset: 2);
    expect(page.totalCount, 4);
    expect(page.totalSizeBytes, 8192);
    final status = await remote.getDocument('doc-1');
    expect(status.status, DocumentStatus.failed);
    expect(status.errorMessage, 'Indexing failed');
    final view = await remote.viewDocument('doc-1');
    expect(view.chunks.map((chunk) => chunk.content), ['First', 'Second']);
    expect(view.viewUrl, 'https://example.test/view');
    expect(await remote.getDocumentDownloadUrl('doc-1'),
        'https://example.test/download');
  });

  test('both embedding operations surface the nested Gemini quota error',
      () async {
    final remote = fakeServer((request) => Response(
          requestOptions: request,
          statusCode: 429,
          data: {
            'detail': {
              'error_code': 'GEMINI_QUOTA_EXCEEDED',
              'message': 'Embedding quota exceeded.'
            },
          },
        ));
    final quota = throwsA(isA<QuotaExceededException>().having(
        (error) => error.message, 'message', 'Embedding quota exceeded.'));
    await expectLater(
        remote.ingestYoutube('https://www.youtube.com/watch?v=video'), quota);
    await expectLater(
        remote.queryDocument(documentId: 'doc-1', query: 'Summary?'), quota);
  });

  test('an older backend can still list PDFs, load details, and upload',
      () async {
    final remote = fakeServer((request) {
      final (status, data) = switch (request.path) {
        '/documents/uploads' => (
            422,
            {
              'detail': [
                {
                  'loc': ['path', 'document_id'],
                  'input': 'uploads'
                }
              ],
            }
          ),
        '/documents' => (
            200,
            {
              'documents': [document]
            }
          ),
        '/documents/doc-1/view' => (404, {'detail': 'Not Found'}),
        '/documents/doc-1' => (200, document),
        '/documents/upload' => (201, document),
        _ => throw StateError('Unexpected route'),
      };
      return Response(requestOptions: request, statusCode: status, data: data);
    });

    final page = await remote.getUploads(fileType: 'pdf', search: 'notes');
    expect(page.hasServerSummary, isFalse);
    expect(page.documents.single.name, 'notes.pdf');
    final view = await remote.viewDocument('doc-1');
    expect(view.document.status, DocumentStatus.ready);
    expect(view.viewUrl, isNull);
    final file =
        XFile.fromData(Uint8List(1), path: 'notes.pdf', name: 'notes.pdf');
    expect(
        (await remote.uploadDocument(file: file)).status, DocumentStatus.ready);
  });

  test('server analytics totals, timeline and provider values are mapped', () {
    final analytics = AnalyticsModel.fromJson({
      'total_tokens': 300,
      'prompt_tokens': 200,
      'completion_tokens': 100,
      'total_requests': 2,
      'estimated_cost_usd': 0.02,
      'timeline': [
        {'label': 'Sat', 'date': '2026-12-05', 'total_tokens': 300}
      ],
      'providers': [
        {'provider': 'gemini', 'tokens': 300, 'requests': 2}
      ],
    });
    expect(analytics.totalTokensUsed, 300);
    expect(analytics.promptTokens, 200);
    expect(analytics.completionTokens, 100);
    expect(analytics.estimatedCostUsd, 0.02);
    expect(analytics.dailyUsage.single.label, 'Sat');
    expect(analytics.providerBreakdown.single.requestsCount, 2);
  });

  test('tagged HTML becomes a preview without raw markup in the chat bubble',
      () {
    const tag =
        '<antArtifact identifier="demo" type="html" title="Demo" language="html">';
    const html = '<html><body>Example</body></html>';
    const message = 'Here is the page.\n$tag$html</antArtifact>';
    final artifact =
        MessageModel.fromJson({'role': 'assistant', 'content': message})
            .artifact!;
    expect(artifact.language, 'html');
    expect(artifact.title, 'Demo');
    expect(artifact.content, html);
    expect(MessageModel.displayContent(message), 'Here is the page.');
    expect(
        MessageModel.displayContent('Here is the page.\n$tag$html',
            streaming: true),
        'Here is the page.');
  });
}
