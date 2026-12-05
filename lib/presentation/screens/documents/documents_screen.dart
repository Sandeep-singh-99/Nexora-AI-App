import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../domain/entities/document_entity.dart';
import '../../blocs/documents/document_bloc.dart';
import 'document_details_sheet.dart';
import 'guardrails_dialog.dart';

class DocumentsScreen extends StatefulWidget {
  const DocumentsScreen({super.key});

  @override
  State<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends State<DocumentsScreen> {
  final _search = TextEditingController();
  String? _fileType;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _load() => context.read<DocumentBloc>().add(
        LoadDocuments(fileType: _fileType, search: _search.text.trim()),
      );

  Future<void> _pickAndUpload() async {
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'docx'],
      );
      if (!mounted || file == null) return;
      context.read<DocumentBloc>().add(UploadDocumentEvent(file: file.xFile));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the file picker.')),
      );
    }
  }

  Future<void> _ingestYoutube() async {
    var input = '';
    final url = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: const Text('Ingest YouTube transcript'),
        content: TextField(
          autofocus: true,
          maxLength: 500,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(labelText: 'Video URL or ID'),
          onChanged: (value) => input = value,
          onSubmitted: (value) => Navigator.of(dialogContext).pop(value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(input.trim()),
            child: const Text('Ingest'),
          ),
        ],
      ),
    );
    if (!mounted || url == null || url.isEmpty) return;
    context.read<DocumentBloc>().add(IngestYoutubeEvent(url));
  }

  Future<void> _handleFeedback(DocumentState state) async {
    final warning = state.warning;
    if (warning != null) {
      final confirmed = await GuardrailsDialog.show(
        context: context,
        filename: warning.filename,
        message: warning.message,
        findings: warning.findings,
      );
      if (mounted && confirmed == true) {
        context.read<DocumentBloc>().add(
              UploadDocumentEvent(file: warning.file, confirmSensitive: true),
            );
      }
      return;
    }
    final message = state.error ?? state.notice;
    if (message != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return BlocConsumer<DocumentBloc, DocumentState>(
      listenWhen: (previous, current) =>
          current.warning != null ||
          current.error != null ||
          current.notice != null,
      listener: (_, state) => _handleFeedback(state),
      builder: (context, state) {
        final uploads = state.uploads;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Knowledge Documents'),
            actions: [
              IconButton(
                icon: const Icon(Icons.video_call_outlined),
                tooltip: 'Ingest YouTube',
                onPressed: state.isBusy ? null : _ingestYoutube,
              ),
              IconButton(
                icon: const Icon(Icons.upload_file_outlined),
                tooltip: 'Upload Document',
                onPressed: state.isBusy ? null : _pickAndUpload,
              ),
            ],
          ),
          body: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: state.documents.length + 2,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _search,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) {
                        if (!state.isBusy) _load();
                      },
                      decoration: InputDecoration(
                        labelText: 'Search by filename',
                        suffixIcon: IconButton(
                          tooltip: 'Search',
                          icon: const Icon(Icons.search),
                          onPressed: state.isBusy ? null : _load,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final (label, type) in const [
                          ('All uploads', null),
                          ('PDF', 'pdf'),
                          ('DOCX', 'docx'),
                          ('YouTube', 'youtube'),
                        ])
                          ChoiceChip(
                            label: Text(label),
                            selected: _fileType == type,
                            onSelected: state.isBusy
                                ? null
                                : (_) {
                                    setState(() => _fileType = type);
                                    _load();
                                  },
                          ),
                      ],
                    ),
                    if (uploads != null && uploads.hasServerSummary) ...[
                      const SizedBox(height: 12),
                      Text(
                        '${uploads.totalCount} uploads · ${uploads.pdfCount} PDF · '
                        '${uploads.docxCount} DOCX · ${_formatSize(uploads.totalSizeBytes)}',
                        style: TextStyle(color: colors.textSecondary),
                      ),
                    ],
                    const SizedBox(height: 12),
                    if (state.isBusy) const LinearProgressIndicator(),
                  ],
                );
              }
              if (index <= state.documents.length) {
                final doc = state.documents[index - 1];
                return _documentTile(context, doc, state.isBusy);
              }
              if (state.hasMore) {
                return Center(
                  child: OutlinedButton(
                    onPressed: state.isBusy
                        ? null
                        : () => context.read<DocumentBloc>().add(
                              const LoadDocuments(loadMore: true),
                            ),
                    child: const Text('Load more'),
                  ),
                );
              }
              if (state.documents.isEmpty && !state.isBusy) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: Column(
                    children: [
                      Text(state.error ??
                          (_fileType == 'youtube'
                              ? 'No YouTube transcripts found.'
                              : 'No uploaded documents found.')),
                      if (state.error != null)
                        TextButton(
                            onPressed: _load, child: const Text('Try again'))
                      else if (_fileType != 'youtube')
                        TextButton(
                            onPressed: _pickAndUpload,
                            child: const Text('Upload a PDF or DOCX')),
                    ],
                  ),
                );
              }
              return const SizedBox.shrink();
            },
          ),
        );
      },
    );
  }

  Widget _documentTile(BuildContext context, DocumentEntity doc, bool busy) {
    final colors = context.colors;
    final status = switch (doc.status) {
      DocumentStatus.processing => 'Processing',
      DocumentStatus.ready => 'Ready',
      DocumentStatus.failed => 'Failed',
    };
    final statusColor = switch (doc.status) {
      DocumentStatus.processing => colors.info,
      DocumentStatus.ready => colors.success,
      DocumentStatus.failed => colors.error,
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: Icon(doc.fileType == 'pdf'
            ? Icons.picture_as_pdf_outlined
            : Icons.description_outlined),
        title: Text(doc.name),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(status, style: TextStyle(color: statusColor)),
            if (doc.status == DocumentStatus.failed && doc.errorMessage != null)
              Text(doc.errorMessage!),
            Text('${doc.chunksCount} chunks · ${_formatSize(doc.sizeBytes)} · '
                '${DateHelpers.formatShortDate(doc.createdAt.toLocal())}'),
          ],
        ),
        onTap: () => DocumentDetailsSheet.show(context, doc),
        trailing: IconButton(
          icon: const Icon(Icons.delete_outline),
          tooltip: 'Delete ${doc.name}',
          onPressed: busy
              ? null
              : () =>
                  context.read<DocumentBloc>().add(DeleteDocumentEvent(doc.id)),
        ),
      ),
    );
  }
}

String _formatSize(int bytes) => bytes >= 1024 * 1024
    ? '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB'
    : '${(bytes / 1024).toStringAsFixed(1)} KB';
