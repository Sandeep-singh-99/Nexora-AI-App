import '../../core/network/sse_stream_reader.dart';
import '../../domain/entities/message_entity.dart';

class MessageModel extends MessageEntity {
  const MessageModel({
    required super.id,
    required super.conversationId,
    required super.role,
    required super.content,
    super.thinking,
    super.elapsedSeconds,
    super.thinkingSteps,
    super.status,
    super.citations,
    super.uiPayload,
    super.isByok,
    super.byokProvider,
    super.byokModel,
    super.isStreaming,
    super.artifact,
    required super.createdAt,
  });

  factory MessageModel.fromJson(Map<String, dynamic> json) {
    final citationsList = (json['citations'] as List?)
            ?.map((e) => SearchCitation.fromJson(e as Map<String, dynamic>))
            .toList() ??
        [];

    final thinkingStepsList =
        (json['thinking_steps'] as List?)?.map((e) => e.toString()).toList() ??
            [];

    final content = json['content'] as String? ?? '';
    final artifact = extractArtifact(content);
    final metadata =
        (json['metadata'] ?? json['extra_metadata']) as Map<String, dynamic>? ??
            const {};

    return MessageModel(
      id: json['id'] as String? ?? UniqueKeyString.generate(),
      conversationId: json['conversation_id'] as String? ?? '',
      role: json['role'] as String? ?? 'assistant',
      content: content,
      thinking: json['thinking'] as String?,
      elapsedSeconds: json['elapsed_seconds'] as int?,
      thinkingSteps: thinkingStepsList,
      status: json['status'] as String?,
      citations: citationsList,
      uiPayload: json['ui'] as Map<String, dynamic>?,
      isByok: (json['is_byok'] ?? metadata['is_custom_key']) as bool? ?? false,
      byokProvider: (json['byok_provider'] ?? metadata['provider']) as String?,
      byokModel: (json['byok_model'] ?? metadata['model']) as String?,
      isStreaming: json['is_streaming'] as bool? ?? false,
      artifact: artifact,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'conversation_id': conversationId,
      'role': role,
      'content': content,
      'thinking': thinking,
      'elapsed_seconds': elapsedSeconds,
      'thinking_steps': thinkingSteps,
      'status': status,
      'citations': citations
          .map((c) => {
                'title': c.title,
                'url': c.url,
                'snippet': c.snippet,
                'favicon': c.favicon,
              })
          .toList(),
      'ui': uiPayload,
      'is_byok': isByok,
      'byok_provider': byokProvider,
      'byok_model': byokModel,
      'created_at': createdAt.toIso8601String(),
    };
  }

  static final _artifactTag = RegExp(
    r'<(antArtifact|artifact)\b([^>]*)>([\s\S]*?)</\1\s*>',
    caseSensitive: false,
  );
  static final _attribute = RegExp(
    r'''([\w:-]+)\s*=\s*(?:"([^"]*)"|'([^']*)')''',
  );
  static final _fence = RegExp(r'```([a-zA-Z0-9_-]*)[ \t]*\r?\n([\s\S]*?)```');
  static final _openArtifact =
      RegExp(r'<(?:antArtifact|artifact)\b', caseSensitive: false);

  static String displayContent(String markdown, {bool streaming = false}) {
    if (streaming) {
      final open = _openArtifact.firstMatch(markdown);
      return open == null
          ? markdown
          : markdown.substring(0, open.start).trimRight();
    }
    return markdown.replaceAll(_artifactTag, '').trim();
  }

  static ArtifactMetadata? extractArtifact(String markdown) {
    final tagged = _artifactTag.firstMatch(markdown);
    if (tagged != null) {
      final attributes = {
        for (final match in _attribute.allMatches(tagged.group(2)!))
          match.group(1)!.toLowerCase(): match.group(2) ?? match.group(3)!,
      };
      final inner = tagged.group(3)!.trim();
      final fenced = _fence.matchAsPrefix(inner);
      final code = fenced != null && fenced.end == inner.length
          ? fenced.group(2)!
          : inner;
      final type = attributes['type']?.toLowerCase();
      final language = switch (type) {
        'html' || 'text/html' => 'html',
        'svg' || 'image/svg+xml' => 'svg',
        _ => attributes['language']?.toLowerCase() ?? type ?? 'plaintext',
      };
      return ArtifactMetadata(
        title: attributes['title'] ?? '${language.toUpperCase()} Artifact',
        language: language == 'htm' ? 'html' : language,
        content: code,
      );
    }

    for (final match in _fence.allMatches(markdown)) {
      final language = match.group(1)!.toLowerCase();
      if (const {'html', 'svg', 'python', 'javascript', 'dart', 'jsx', 'tsx'}
          .contains(language)) {
        return ArtifactMetadata(
          title: '${language.toUpperCase()} Artifact',
          language: language,
          content: match.group(2)!,
        );
      }
    }
    return null;
  }
}

class UniqueKeyString {
  static int _counter = 0;
  static String generate() {
    _counter++;
    return 'msg_${DateTime.now().millisecondsSinceEpoch}_$_counter';
  }
}
