import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/errors/exceptions.dart';
import '../../../domain/entities/document_entity.dart';
import '../../blocs/documents/document_bloc.dart';

class DocumentDetailsSheet extends StatefulWidget {
  final DocumentBloc bloc;
  final DocumentEntity document;

  const DocumentDetailsSheet({
    super.key,
    required this.bloc,
    required this.document,
  });

  static void show(BuildContext context, DocumentEntity document) {
    final bloc = context.read<DocumentBloc>();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.9,
        child: DocumentDetailsSheet(bloc: bloc, document: document),
      ),
    );
  }

  @override
  State<DocumentDetailsSheet> createState() => _DocumentDetailsSheetState();
}

class _DocumentDetailsSheetState extends State<DocumentDetailsSheet> {
  late Future<DocumentView> _view;
  late DateTime _viewRequestedAt;
  bool _busy = false;
  String? _error;
  String? _answer;

  @override
  void initState() {
    super.initState();
    _loadView();
  }

  void _loadView() {
    _viewRequestedAt = DateTime.now();
    _view = widget.bloc.viewDocument(widget.document.id);
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) setState(() => _error = documentErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openLink(String? value) async {
    final uri = value == null ? null : Uri.tryParse(value);
    if (!mounted) return;
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      throw ServerException('Could not open the file link.');
    }
  }

  Future<void> _openOriginal(DocumentView view) async {
    if (DateTime.now().difference(_viewRequestedAt) >=
        const Duration(minutes: 9)) {
      setState(_loadView);
      view = await _view;
    }
    await _openLink(view.viewUrl);
  }

  Future<void> _ask() async {
    var input = '';
    final query = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ask this document'),
        scrollable: true,
        content: TextField(
          autofocus: true,
          maxLength: 2000,
          decoration: const InputDecoration(labelText: 'Question'),
          textInputAction: TextInputAction.send,
          onChanged: (value) => input = value,
          onSubmitted: (value) => Navigator.pop(context, value.trim()),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(context, input.trim()),
            child: const Text('Ask'),
          ),
        ],
      ),
    );
    if (!mounted || query == null || query.isEmpty) return;
    await _run(() async {
      final answer = await widget.bloc.queryDocument(widget.document.id, query);
      if (mounted) setState(() => _answer = answer);
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<DocumentBloc, DocumentState>(
      bloc: widget.bloc,
      listenWhen: (previous, current) {
        final id = widget.document.id;
        return previous.documents.any((doc) =>
                doc.id == id && doc.status == DocumentStatus.processing) &&
            current.documents.any((doc) =>
                doc.id == id && doc.status != DocumentStatus.processing);
      },
      listener: (_, __) => setState(_loadView),
      child: SafeArea(
        top: false,
        child: FutureBuilder<DocumentView>(
          future: _view,
          builder: (context, snapshot) {
            final view = snapshot.data;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ListTile(
                  title: Text(widget.document.name),
                  trailing: IconButton(
                    tooltip: 'Close document',
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (view?.viewUrl != null)
                        OutlinedButton(
                          onPressed: _busy
                              ? null
                              : () => _run(() => _openOriginal(view!)),
                          child: const Text('Open original'),
                        ),
                      if (widget.document.fileType != 'youtube')
                        OutlinedButton(
                          onPressed: _busy
                              ? null
                              : () => _run(() async {
                                    final url = await widget.bloc
                                        .getDownloadUrl(widget.document.id);
                                    await _openLink(url);
                                  }),
                          child: const Text('Download original'),
                        ),
                      if ((view?.document ?? widget.document).status ==
                          DocumentStatus.ready)
                        FilledButton(
                            onPressed: _busy ? null : _ask,
                            child: const Text('Ask this document')),
                    ],
                  ),
                ),
                if (_busy) const LinearProgressIndicator(),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(_error!,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error)),
                  ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: 1 + (view?.chunks.length ?? 0),
                    itemBuilder: (context, index) {
                      if (index > 0) {
                        final chunk = view!.chunks[index - 1];
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              chunk.pageNumber == null
                                  ? 'Chunk ${chunk.index + 1}'
                                  : 'Page ${chunk.pageNumber}',
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            const SizedBox(height: 4),
                            SelectableText(chunk.content),
                            const Divider(height: 24),
                          ],
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_answer != null) ...[
                            Text('Answer',
                                style: Theme.of(context).textTheme.titleMedium),
                            const SizedBox(height: 8),
                            SelectableText(_answer!),
                            const SizedBox(height: 16),
                          ],
                          if (snapshot.connectionState != ConnectionState.done)
                            const Center(child: CircularProgressIndicator())
                          else if (snapshot.hasError) ...[
                            Text(documentErrorMessage(snapshot.error!)),
                            TextButton(
                              onPressed: () => setState(_loadView),
                              child: const Text('Retry preview'),
                            ),
                          ] else if (view != null && view.chunks.isEmpty)
                            Text(switch (view.document.status) {
                              DocumentStatus.processing =>
                                'This document is still processing.',
                              DocumentStatus.failed =>
                                view.document.errorMessage ??
                                    'Document processing failed.',
                              DocumentStatus.ready =>
                                'No extracted text is available.',
                            }),
                        ],
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
