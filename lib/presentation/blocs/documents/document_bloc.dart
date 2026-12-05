import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:cross_file/cross_file.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/errors/exceptions.dart';
import '../../../domain/entities/document_entity.dart';
import '../../../domain/repositories/document_repository.dart';

sealed class DocumentEvent {
  const DocumentEvent();
}

sealed class DocumentAction extends DocumentEvent {
  const DocumentAction();
}

class LoadDocuments extends DocumentAction {
  final String? fileType;
  final String search;
  final bool loadMore;

  const LoadDocuments({this.fileType, this.search = '', this.loadMore = false});
}

class UploadDocumentEvent extends DocumentAction {
  final XFile file;
  final bool confirmSensitive;

  const UploadDocumentEvent(
      {required this.file, this.confirmSensitive = false});
}

class DeleteDocumentEvent extends DocumentAction {
  final String id;

  const DeleteDocumentEvent(this.id);
}

class IngestYoutubeEvent extends DocumentAction {
  final String url;

  const IngestYoutubeEvent(this.url);
}

class _PollDocuments extends DocumentEvent {
  const _PollDocuments();
}

class SensitiveUpload {
  final XFile file;
  final String filename;
  final String message;
  final List<SensitiveFinding> findings;

  const SensitiveUpload(this.file, this.filename, this.message, this.findings);
}

class DocumentState extends Equatable {
  final UploadedDocuments? uploads;
  final List<DocumentEntity> documents;
  final bool isBusy;
  final bool hasMore;
  final String? error;
  final String? notice;
  final SensitiveUpload? warning;

  const DocumentState({
    this.uploads,
    this.documents = const [],
    this.isBusy = false,
    this.hasMore = false,
    this.error,
    this.notice,
    this.warning,
  });

  DocumentState copyWith({
    UploadedDocuments? uploads,
    bool clearUploads = false,
    List<DocumentEntity>? documents,
    bool? isBusy,
    bool? hasMore,
    String? error,
    String? notice,
    SensitiveUpload? warning,
  }) =>
      DocumentState(
        uploads: clearUploads ? null : uploads ?? this.uploads,
        documents: documents ?? this.documents,
        isBusy: isBusy ?? this.isBusy,
        hasMore: hasMore ?? this.hasMore,
        error: error,
        notice: notice,
        warning: warning,
      );

  @override
  List<Object?> get props =>
      [uploads, documents, isBusy, hasMore, error, notice, warning];
}

class DocumentBloc extends Bloc<DocumentEvent, DocumentState> {
  static const _pageSize = 100;
  final DocumentRepository _repository;
  final Duration pollInterval;
  final _processing = <String>{};
  Timer? _pollTimer;
  String? _fileType;
  String _search = '';
  int _nextOffset = 0;

  DocumentBloc(this._repository,
      {this.pollInterval = const Duration(seconds: 2)})
      : super(const DocumentState()) {
    on<DocumentAction>(_onAction, transformer: sequential());
    on<_PollDocuments>(_pollDocuments);
  }

  Future<DocumentView> viewDocument(String id) => _repository.viewDocument(id);

  Future<String> getDownloadUrl(String id) => _repository.getDownloadUrl(id);

  Future<String> queryDocument(String id, String query) =>
      _repository.queryDocument(documentId: id, query: query);

  Future<void> _onAction(
      DocumentAction event, Emitter<DocumentState> emit) async {
    emit(state.copyWith(isBusy: true));
    try {
      switch (event) {
        case LoadDocuments():
          final changedFilter = !event.loadMore &&
              (_fileType != event.fileType || _search != event.search);
          if (!event.loadMore) {
            _fileType = event.fileType;
            _search = event.search;
            _nextOffset = 0;
          }
          if (changedFilter) {
            emit(state.copyWith(
                documents: const [], clearUploads: true, hasMore: false));
          }
          await _loadPage(emit, append: event.loadMore);
        case UploadDocumentEvent():
          final doc = await _repository.uploadDocument(
            file: event.file,
            confirmSensitive: event.confirmSensitive,
          );
          _track([doc]);
          if (_matches(doc)) {
            emit(state.copyWith(documents: [
              doc,
              ...state.documents.where((item) => item.id != doc.id),
            ]));
          } else {
            emit(state.copyWith(
              notice: 'Uploaded ${doc.name}. It is outside the current filter.',
            ));
          }
          await _loadPage(emit, uploadedId: doc.id);
        case DeleteDocumentEvent():
          await _repository.deleteDocument(event.id);
          _processing.remove(event.id);
          emit(state.copyWith(documents: [
            for (final doc in state.documents)
              if (doc.id != event.id) doc,
          ]));
          await _loadPage(emit);
        case IngestYoutubeEvent():
          final doc = await _repository.ingestYoutube(event.url);
          _track([doc]);
          if (_matches(doc)) await _loadPage(emit);
          emit(state.copyWith(
              isBusy: false, notice: 'YouTube transcript added.'));
      }
    } on SensitiveDataException catch (error) {
      if (event is! UploadDocumentEvent || event.confirmSensitive) {
        emit(state.copyWith(isBusy: false, error: error.message));
        return;
      }
      final details = error.piiDetails;
      final findings = (details['findings'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(SensitiveFinding.fromJson)
          .toList();
      emit(state.copyWith(
        isBusy: false,
        warning: SensitiveUpload(
          event.file,
          details['filename'] as String? ?? event.file.name,
          error.message,
          findings,
        ),
      ));
    } catch (error) {
      emit(state.copyWith(isBusy: false, error: documentErrorMessage(error)));
    }
  }

  bool _matches(DocumentEntity doc) {
    final type = doc.fileType.toLowerCase();
    final typeMatches =
        _fileType == null ? type == 'pdf' || type == 'docx' : _fileType == type;
    return typeMatches &&
        doc.name.toLowerCase().contains(_search.toLowerCase());
  }

  Future<void> _loadPage(Emitter<DocumentState> emit,
      {bool append = false, String? uploadedId}) async {
    if (_fileType == 'youtube') {
      final documents =
          (await _repository.getDocuments()).where(_matches).toList();
      _track(documents);
      emit(state.copyWith(
        clearUploads: true,
        documents: documents,
        isBusy: false,
        hasMore: false,
      ));
      return;
    }

    final offset = append ? _nextOffset : 0;
    final page = await _repository.getUploads(
        fileType: _fileType, search: _search, limit: _pageSize, offset: offset);
    final documents = <String, DocumentEntity>{
      for (final doc in state.documents)
        if (append || doc.id == uploadedId) doc.id: doc,
      for (final doc in page.documents) doc.id: doc,
    }.values.toList();
    _nextOffset = offset + page.documents.length;
    _track(documents);
    emit(state.copyWith(
      uploads: page,
      documents: documents,
      hasMore:
          page.documents.length == _pageSize && _nextOffset < page.totalCount,
      isBusy: false,
    ));
  }

  void _track(Iterable<DocumentEntity> documents) {
    for (final doc in documents) {
      if (doc.status == DocumentStatus.processing) {
        _processing.add(doc.id);
      } else {
        _processing.remove(doc.id);
      }
    }
    _schedulePoll();
  }

  void _schedulePoll() {
    if (isClosed || _processing.isEmpty || _pollTimer != null) return;
    _pollTimer = Timer(pollInterval, () {
      if (!isClosed) add(const _PollDocuments());
    });
  }

  Future<void> _pollDocuments(
      _PollDocuments event, Emitter<DocumentState> emit) async {
    try {
      for (final id in _processing.toList()) {
        if (emit.isDone || !_processing.contains(id)) continue;
        try {
          final doc = await _repository.getDocument(id);
          if (emit.isDone || !_processing.contains(id)) continue;
          if (doc.status != DocumentStatus.processing) _processing.remove(id);
          if (state.documents.any((item) => item.id == id && item != doc)) {
            emit(state.copyWith(documents: [
              for (final item in state.documents) item.id == id ? doc : item,
            ]));
          } else if (doc.status == DocumentStatus.failed) {
            emit(state.copyWith(
              error: doc.errorMessage ?? '${doc.name} could not be indexed.',
            ));
          }
        } on ServerException catch (error) {
          if (error.statusCode == 404 &&
              _processing.remove(id) &&
              !emit.isDone) {
            emit(state.copyWith(
                documents:
                    state.documents.where((doc) => doc.id != id).toList()));
          }
        }
      }
    } finally {
      _pollTimer = null;
      if (!emit.isDone) _schedulePoll();
    }
  }

  @override
  Future<void> close() {
    _pollTimer?.cancel();
    _processing.clear();
    return super.close();
  }
}

String documentErrorMessage(Object error) => switch (error) {
      ServerException(:final message) => message,
      QuotaExceededException(:final message) => message,
      _ => 'Something went wrong. Try again.',
    };
