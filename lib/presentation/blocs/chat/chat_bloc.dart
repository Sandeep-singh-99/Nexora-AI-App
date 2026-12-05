import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/network/sse_stream_reader.dart';
import '../../../data/models/message_model.dart';
import '../../../domain/entities/message_entity.dart';
import '../../../domain/repositories/chat_repository.dart';
import '../../../domain/repositories/conversation_repository.dart';
import 'chat_event.dart';
import 'chat_state.dart';

class ChatBloc extends Bloc<ChatEvent, ChatState> {
  final ChatRepository _chatRepository;
  final ConversationRepository _conversationRepository;

  StreamSubscription<SseEvent>? _streamSubscription;
  CancelToken? _cancelToken;
  int _chatRevision = 0;
  final _pendingTokens = StringBuffer();
  Timer? _tokenFlushTimer;

  ChatBloc({
    required ChatRepository chatRepository,
    required ConversationRepository conversationRepository,
  })  : _chatRepository = chatRepository,
        _conversationRepository = conversationRepository,
        super(ChatInitial()) {
    on<LoadMessages>(_onLoadMessages);
    on<SendMessage>(_onSendMessage);
    on<StopGeneration>(_onStopGeneration);
    on<RegenerateLastResponse>(_onRegenerateLastResponse);
    on<ToggleThinkingExpanded>(_onToggleThinkingExpanded);
    on<ClearChatError>(_onClearChatError);
    on<ResetChat>(_onResetChat);

    on<_StreamUpdate>(_onStreamUpdate);
  }

  Future<void> _onLoadMessages(
    LoadMessages event,
    Emitter<ChatState> emit,
  ) async {
    final revision = ++_chatRevision;
    unawaited(_cancelStream());
    emit(ChatLoading());
    try {
      final messages =
          await _conversationRepository.getMessages(event.conversationId);
      if (revision != _chatRevision || emit.isDone) return;
      // Deduplicate consecutive identical messages if present
      final deduped = <MessageEntity>[];
      for (final m in messages) {
        if (deduped.isNotEmpty &&
            deduped.last.role == m.role &&
            deduped.last.content.trim() == m.content.trim()) {
          continue;
        }
        deduped.add(m);
      }
      emit(ChatLoaded(messages: deduped));
    } catch (e) {
      if (revision == _chatRevision && !emit.isDone) {
        emit(ChatError(e.toString()));
      }
    }
  }

  Future<void> _onSendMessage(
    SendMessage event,
    Emitter<ChatState> emit,
  ) async {
    final revision = ++_chatRevision;
    final cancellation = _cancelStream();
    List<MessageEntity> currentMessages = [];
    Set<String> expandedThinking = {};

    if (state is ChatLoaded) {
      final s = state as ChatLoaded;
      currentMessages = List.from(s.messages);
      expandedThinking = Set.from(s.expandedThinkingMessageIds);
    }

    final userMessage = MessageEntity(
      id: UniqueKeyString.generate(),
      conversationId: event.conversationId,
      role: 'user',
      content: event.content,
      createdAt: DateTime.now(),
    );

    final assistantMessageId = UniqueKeyString.generate();
    final assistantPlaceholder = MessageEntity(
      id: assistantMessageId,
      conversationId: event.conversationId,
      role: 'assistant',
      content: '',
      isStreaming: true,
      createdAt: DateTime.now(),
    );

    currentMessages.add(userMessage);
    currentMessages.add(assistantPlaceholder);

    emit(ChatLoaded(
      messages: currentMessages,
      isStreaming: true,
      activeStatus: 'Starting generation...',
      expandedThinkingMessageIds: expandedThinking,
    ));

    // Save user message to backend DB asynchronously
    final userPromptTokens = (event.content.length / 4).ceil().clamp(5, 999999);
    unawaited(_conversationRepository.addMessage(
      conversationId: event.conversationId,
      content: event.content,
      role: 'user',
      metadata: {
        'prompt_tokens': userPromptTokens,
        'tokens_used': userPromptTokens,
      },
    ).catchError((_) => userMessage));

    await cancellation;
    if (revision != _chatRevision || emit.isDone) return;
    final cancelToken = CancelToken();
    _cancelToken = cancelToken;

    try {
      final stream = _chatRepository.streamChat(
        conversationId: event.conversationId,
        message: event.content,
        model: event.model,
        documentId: event.documentId,
        cancelToken: cancelToken,
      );

      _streamSubscription = stream.listen(
        (event) {
          if (!identical(cancelToken, _cancelToken)) return;
          if (event is SseTokenEvent) {
            _pendingTokens.write(event.token);
            _tokenFlushTimer ??= Timer(const Duration(milliseconds: 40), () {
              add(_StreamUpdate(cancelToken));
            });
          } else {
            final update = event is SseEndEvent
                ? SseEndEvent(
                    messageId: event.messageId,
                    conversationId:
                        event.conversationId ?? userMessage.conversationId,
                    metadata: event.metadata,
                  )
                : event;
            add(_StreamUpdate(cancelToken, update));
          }
        },
        onError: (Object error) {
          if (!identical(cancelToken, _cancelToken)) return;
          final event = error is DioException && CancelToken.isCancel(error)
              ? const SseEndEvent()
              : SseErrorEvent(
                  errorCode: 'NETWORK_ERROR', message: error.toString());
          add(_StreamUpdate(cancelToken, event));
        },
        onDone: () {
          if (identical(cancelToken, _cancelToken)) {
            add(_StreamUpdate(cancelToken, const SseEndEvent()));
          }
        },
      );
    } catch (e) {
      unawaited(_cancelStream());
      emit(ChatError(e.toString()));
    }
  }

  String _takePendingTokens() {
    _tokenFlushTimer?.cancel();
    _tokenFlushTimer = null;
    final tokens = _pendingTokens.toString();
    _pendingTokens.clear();
    return tokens;
  }

  Future<void> _cancelStream() async {
    _takePendingTokens();
    final token = _cancelToken;
    final subscription = _streamSubscription;
    _cancelToken = null;
    _streamSubscription = null;
    token?.cancel();
    await subscription?.cancel();
  }

  ChatLoaded _replaceReply(ChatLoaded chat, MessageEntity reply) =>
      chat.copyWith(
          messages: [...chat.messages.take(chat.messages.length - 1), reply]);

  Future<void> _onStreamUpdate(
      _StreamUpdate update, Emitter<ChatState> emit) async {
    if (!identical(update.cancelToken, _cancelToken)) return;
    final chat = state;
    if (chat is! ChatLoaded || !chat.isStreaming || chat.messages.isEmpty) {
      return;
    }
    final reply = chat.messages.last;
    switch (update.event) {
      case null:
        final tokens = _takePendingTokens();
        if (tokens.isNotEmpty) {
          emit(_replaceReply(
              chat, reply.copyWith(content: reply.content + tokens)));
        }
      case SseStatusEvent(:final status, :final message):
        emit(chat.copyWith(activeStatus: message ?? status));
      case SseThinkingEvent(:final thought, :final elapsedSeconds, :final step):
        final thinking = reply.thinking ?? '';
        final steps = reply.thinkingSteps;
        emit(_replaceReply(
            chat,
            reply.copyWith(
              thinking: thinking.isEmpty ? thought : '$thinking\n$thought',
              elapsedSeconds: elapsedSeconds,
              thinkingSteps: step != null && !steps.contains(step)
                  ? [...steps, step]
                  : steps,
            )));
      case SseSearchEvent(:final results):
        emit(_replaceReply(
            chat, reply.copyWith(citations: [...reply.citations, ...results])));
      case SseUiEvent(:final type, :final props):
        emit(_replaceReply(
            chat, reply.copyWith(uiPayload: {'type': type, 'props': props})));
      case SseCustomKeyMetaEvent(:final isByok, :final provider, :final model):
        emit(_replaceReply(
            chat,
            reply.copyWith(
              isByok: isByok,
              byokProvider: provider,
              byokModel: model,
            )));
      case SseEndEvent event:
        final content = reply.content + _takePendingTokens();
        final artifact = MessageModel.extractArtifact(content);
        unawaited(_cancelStream());
        emit(_replaceReply(
                chat,
                reply.copyWith(
                    content: content, isStreaming: false, artifact: artifact))
            .copyWith(isStreaming: false, clearActiveStatus: true));
        await _persistReply(chat, reply, content, event);
      case SseErrorEvent(:final errorCode, :final message):
        final stopped = _finishPartialReply(chat);
        unawaited(_cancelStream());
        emit(stopped.copyWith(
          errorMessage: message,
          isQuotaExceeded: errorCode.contains('QUOTA_EXCEEDED') ||
              message.toLowerCase().contains('quota'),
        ));
      default:
        break;
    }
  }

  Future<void> _persistReply(
    ChatLoaded chat,
    MessageEntity reply,
    String content,
    SseEndEvent event,
  ) async {
    final conversationId = event.conversationId;
    if (content.isNotEmpty) {
      final completionTokens = (content.length / 4).ceil().clamp(5, 999999);
      try {
        await _conversationRepository.addMessage(
          conversationId: conversationId ?? reply.conversationId,
          content: content,
          role: 'assistant',
          metadata: {
            'completion_tokens': completionTokens,
            'tokens_used': completionTokens,
            if (reply.isByok) 'is_custom_key': true,
            if (reply.byokProvider != null) 'provider': reply.byokProvider,
            if (reply.byokModel != null) 'model': reply.byokModel,
            if (event.metadata != null) ...event.metadata!,
          },
        );
      } catch (_) {}
    }
    if (chat.messages.length == 2 && conversationId != null) {
      try {
        await _conversationRepository.autoGenerateTitle(
          conversationId,
          message: chat.messages.first.content,
          assistantResponse: content,
        );
      } catch (_) {}
    }
  }

  void _onResetChat(ResetChat event, Emitter<ChatState> emit) {
    _chatRevision++;
    unawaited(_cancelStream());
    emit(const ChatLoaded(messages: []));
  }

  ChatLoaded _finishPartialReply(ChatLoaded chat) {
    final reply = chat.messages.last;
    return _replaceReply(
        chat,
        reply.copyWith(
          content: reply.content + _takePendingTokens(),
          isStreaming: false,
        )).copyWith(isStreaming: false, clearActiveStatus: true);
  }

  void _onStopGeneration(StopGeneration event, Emitter<ChatState> emit) {
    final chat = state;
    if (chat is! ChatLoaded || !chat.isStreaming || chat.messages.isEmpty) {
      return;
    }
    emit(_finishPartialReply(chat));
    _chatRevision++;
    unawaited(_cancelStream());
  }

  void _onRegenerateLastResponse(
    RegenerateLastResponse event,
    Emitter<ChatState> emit,
  ) {
    if (state is! ChatLoaded) return;
    final s = state as ChatLoaded;
    if (s.messages.length < 2) return;

    // Find last user message
    final messages = List<MessageEntity>.from(s.messages);
    final lastMessage = messages.last;
    if (lastMessage.role == 'assistant') {
      messages.removeLast(); // Remove assistant response
    }
    final userMessage = messages.lastWhere((m) => m.role == 'user',
        orElse: () => messages.first);

    emit(s.copyWith(messages: messages));
    add(SendMessage(
      conversationId: event.conversationId,
      content: userMessage.content,
      model: event.model,
    ));
  }

  void _onToggleThinkingExpanded(
    ToggleThinkingExpanded event,
    Emitter<ChatState> emit,
  ) {
    if (state is! ChatLoaded) return;
    final s = state as ChatLoaded;
    final set = Set<String>.from(s.expandedThinkingMessageIds);
    if (set.contains(event.messageId)) {
      set.remove(event.messageId);
    } else {
      set.add(event.messageId);
    }
    emit(s.copyWith(expandedThinkingMessageIds: set));
  }

  void _onClearChatError(
    ClearChatError event,
    Emitter<ChatState> emit,
  ) {
    if (state is ChatLoaded) {
      final s = state as ChatLoaded;
      emit(s.copyWith(clearErrorMessage: true, isQuotaExceeded: false));
    }
  }

  @override
  Future<void> close() async {
    _chatRevision++;
    final cancellation = _cancelStream();
    await super.close();
    await cancellation;
  }
}

class _StreamUpdate extends ChatEvent {
  const _StreamUpdate(this.cancelToken, [this.event]);

  final CancelToken cancelToken;
  final SseEvent? event;
}
