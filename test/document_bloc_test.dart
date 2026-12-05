import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora_ai_app/core/errors/exceptions.dart';
import 'package:nexora_ai_app/domain/entities/document_entity.dart';
import 'package:nexora_ai_app/domain/repositories/document_repository.dart';
import 'package:nexora_ai_app/presentation/blocs/documents/document_bloc.dart';
import 'package:nexora_ai_app/presentation/screens/documents/documents_screen.dart';

DocumentEntity _document(DocumentStatus status, {String? error}) =>
    DocumentEntity(
      id: 'doc-1',
      name: 'notes.pdf',
      fileType: 'pdf',
      sizeBytes: 128,
      chunksCount: status == DocumentStatus.ready ? 1 : 0,
      status: status,
      errorMessage: error,
      createdAt: DateTime.utc(2026),
    );

class _Documents extends Fake implements DocumentRepository {
  DocumentEntity? uploaded;
  final statuses = <DocumentEntity>[];
  final confirmations = <bool>[];
  bool requiresConfirmation = false;
  int polls = 0;

  @override
  Future<DocumentEntity> uploadDocument(
      {required XFile file, bool confirmSensitive = false}) async {
    confirmations.add(confirmSensitive);
    if (requiresConfirmation && !confirmSensitive) {
      throw SensitiveDataException('Personal data was found.', piiDetails: {
        'filename': 'notes.pdf',
        'findings': [
          {'category': 'Email addresses', 'count': 2}
        ],
      });
    }
    return uploaded = _document(requiresConfirmation
        ? DocumentStatus.ready
        : DocumentStatus.processing);
  }

  @override
  Future<UploadedDocuments> getUploads(
          {String? fileType,
          String? search,
          int limit = 100,
          int offset = 0}) async =>
      UploadedDocuments(
        totalCount: uploaded == null ? 0 : 1,
        pdfCount: uploaded == null ? 0 : 1,
        docxCount: 0,
        totalSizeBytes: uploaded?.sizeBytes ?? 0,
        documents: [if (uploaded != null) uploaded!],
      );

  @override
  Future<DocumentEntity> getDocument(String id) async => statuses[polls++];
}

void main() {
  testWidgets(
      'guardrail dismissal does not upload and confirmation retries the same file',
      (tester) async {
    final repo = _Documents()..requiresConfirmation = true;
    final bloc = DocumentBloc(repo);
    addTearDown(bloc.close);
    await tester.pumpWidget(BlocProvider.value(
      value: bloc,
      child: const MaterialApp(home: DocumentsScreen()),
    ));
    await tester.pumpAndSettle();
    final event = UploadDocumentEvent(
        file:
            XFile.fromData(Uint8List(1), path: 'notes.pdf', name: 'notes.pdf'));
    bloc.add(event);
    await tester.pumpAndSettle();
    expect(find.textContaining('Email addresses'), findsOneWidget);
    await tester.tap(find.text('Cancel upload'));
    await tester.pumpAndSettle();
    expect(repo.confirmations, [false]);

    bloc.add(event);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Upload anyway'));
    await tester.pumpAndSettle();
    expect(repo.confirmations, [false, false, true]);
    expect(find.text('Ready'), findsOneWidget);
  });

  for (final terminal in [DocumentStatus.ready, DocumentStatus.failed]) {
    testWidgets(
        'an accepted upload stays visible and polling stops on ${terminal.name}',
        (tester) async {
      const interval = Duration(seconds: 1);
      final repo = _Documents()
        ..statuses.addAll([
          _document(DocumentStatus.processing),
          _document(terminal,
              error: terminal == DocumentStatus.failed
                  ? 'Embedding failed'
                  : null),
        ]);
      final bloc = DocumentBloc(repo, pollInterval: interval);
      addTearDown(bloc.close);

      bloc.add(UploadDocumentEvent(
          file: XFile.fromData(Uint8List(1),
              path: 'notes.pdf', name: 'notes.pdf')));
      await tester.pump();
      expect(bloc.state.documents.single.status, DocumentStatus.processing);
      expect(repo.polls, 0);
      await tester.pump(interval);
      expect(bloc.state.documents.single.status, DocumentStatus.processing);
      await tester.pump(interval);
      expect(bloc.state.documents.single.status, terminal);
      if (terminal == DocumentStatus.failed) {
        expect(bloc.state.documents.single.errorMessage, 'Embedding failed');
      }
      await tester.pump(interval * 2);
      expect(repo.polls, 2);
    });
  }
}
