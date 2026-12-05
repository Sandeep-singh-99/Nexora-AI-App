import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/utils/haptic_utils.dart';
import '../../../domain/entities/conversation_entity.dart';
import '../../../domain/entities/message_entity.dart';
import '../../blocs/chat/chat_bloc.dart';
import '../../blocs/chat/chat_event.dart';
import '../../blocs/chat/chat_state.dart';
import '../../blocs/conversation/conversation_bloc.dart';
import '../../blocs/conversation/conversation_event.dart';
import '../../blocs/conversation/conversation_state.dart';
import '../../blocs/settings/settings_bloc.dart';
import '../artifacts/artifact_viewer_modal.dart';
import 'components/chat_input_bar.dart';
import 'components/chat_palette.dart';
import 'components/chat_welcome.dart';
import 'components/conversation_drawer.dart';
import 'components/message_bubble.dart';

class MainChatScreen extends StatefulWidget {
  const MainChatScreen({super.key});

  @override
  State<MainChatScreen> createState() => _MainChatScreenState();
}

class _MainChatScreenState extends State<MainChatScreen> {
  final _textController = TextEditingController();
  final _composerFocus = FocusNode();
  final _scrollController = ScrollController();
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  bool _showScrollToBottom = false;
  bool _isSubmitting = false;
  bool _sidebarVisible = true;
  bool _wasLoadingChat = false;
  bool _wasStreaming = false;
  bool _scrollScheduled = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_scrollListener);
    context.read<ConversationBloc>().add(const LoadConversations());
  }

  @override
  void dispose() {
    _textController.dispose();
    _composerFocus.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollListener() {
    final show = _scrollController.position.extentAfter > 300;
    if (show != _showScrollToBottom) {
      setState(() => _showScrollToBottom = show);
    }
  }

  void _scrollToBottom({bool animate = false}) {
    if (_scrollScheduled && !animate) return;
    _scrollScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollScheduled = false;
      if (!mounted || !_scrollController.hasClients) return;
      final bottom = _scrollController.position.maxScrollExtent;
      if (animate && !MediaQuery.disableAnimationsOf(context)) {
        _scrollController.animateTo(
          bottom,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOut,
        );
      } else {
        _scrollController.jumpTo(bottom);
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _newChat() {
    HapticUtils.lightImpact();
    _dismissChatInput();
    _textController.clear();
    context.read<ConversationBloc>().add(ResetToNewChat());
    context.read<ChatBloc>().add(ResetChat());
  }

  void _dismissChatInput() {
    // Clear the chat's focus history so closing the drawer cannot restore it.
    _composerFocus.enclosingScope?.focusedChild?.unfocus();
  }

  Future<void> _send(String text, String model, String? conversationId) async {
    if (_isSubmitting) return;
    final chat = context.read<ChatBloc>();
    final state = chat.state;
    if (state is ChatLoaded && state.isStreaming) return;

    if (conversationId == null) {
      setState(() => _isSubmitting = true);
      final completer = Completer<ConversationEntity>();
      context.read<ConversationBloc>().add(
            CreateConversation(
              initialMessage: text,
              model: model,
              completer: completer,
            ),
          );
      try {
        conversationId = (await completer.future).id;
      } catch (_) {
        if (mounted) {
          if (_textController.text.isEmpty) _textController.text = text;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('Could not start a chat. Try sending again.')),
          );
        }
        return;
      } finally {
        if (mounted) setState(() => _isSubmitting = false);
      }
    }

    if (!mounted) return;
    chat.add(SendMessage(
        conversationId: conversationId, content: text, model: model));
    _scrollToBottom();
  }

  String? _selection(ConversationState state) =>
      state is ConversationLoaded ? state.selectedConversationId : null;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final settings = context.watch<SettingsBloc>().state;
    final conversation = context.watch<ConversationBloc>().state;
    final selectedId = _selection(conversation);
    final title = conversation is ConversationLoaded
        ? conversation.currentConversation?.title
        : null;

    return BlocListener<ConversationBloc, ConversationState>(
      listenWhen: (previous, current) =>
          current is ConversationLoaded &&
          (previous is! ConversationLoaded ||
              _selection(previous) != _selection(current)),
      listener: (context, state) {
        final chat = context.read<ChatBloc>();
        final id = _selection(state);
        final chatState = chat.state;
        final currentId =
            chatState is ChatLoaded && chatState.messages.isNotEmpty
                ? chatState.messages.first.conversationId
                : null;

        if (id == null) {
          chat.add(ResetChat());
        } else if (id != currentId && !_isSubmitting) {
          chat.add(LoadMessages(id));
        }
      },
      child: LayoutBuilder(
        builder: (context, viewport) {
          final wide = viewport.maxWidth >= 920;
          final sidebarOpen = wide && _sidebarVisible;

          void closeDrawer() => _scaffoldKey.currentState?.closeDrawer();
          final sidebar = ConversationDrawer(
            isModal: !wide,
            onClose: wide
                ? () => setState(() => _sidebarVisible = false)
                : closeDrawer,
            onSelect: (id) {
              _dismissChatInput();
              if (!wide) closeDrawer();
              HapticUtils.selectionClick();
              context.read<ConversationBloc>().add(SelectConversation(id));
            },
            onNewChat: () {
              if (!wide) closeDrawer();
              _newChat();
            },
          );

          return Scaffold(
            key: _scaffoldKey,
            backgroundColor: WorkspacePalette.canvas(colors),
            drawer: wide ? null : sidebar,
            body: Row(
              children: [
                if (sidebarOpen) SizedBox(width: 284, child: sidebar),
                Expanded(
                  key: const ValueKey('chat-workspace'),
                  child: SafeArea(
                    bottom: false,
                    child: Column(
                      children: [
                        _header(
                          title: title ?? 'New chat',
                          settings: settings,
                          onOpenSidebar: sidebarOpen
                              ? null
                              : () {
                                  HapticUtils.lightImpact();
                                  if (wide) {
                                    setState(() => _sidebarVisible = true);
                                  } else {
                                    _scaffoldKey.currentState?.openDrawer();
                                  }
                                },
                        ),
                        Expanded(
                            child: _chatBody(settings.activeModel, selectedId)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _header({
    required String title,
    required SettingsState settings,
    required VoidCallback? onOpenSidebar,
  }) {
    final colors = context.colors;
    final accent = WorkspacePalette.accent(colors);
    final model = settings.activeModel;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.background,
        border: Border(bottom: BorderSide(color: colors.borderSubtle)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 68),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 6, 12, 6),
          child: Row(
            children: [
              if (onOpenSidebar != null)
                IconButton(
                  tooltip: 'Open sidebar',
                  onPressed: onOpenSidebar,
                  icon: const Icon(Icons.menu_rounded),
                  color: colors.textSecondary,
                ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 17,
                          letterSpacing: -.2,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (model.isNotEmpty)
                      Text(
                        model,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: colors.textSecondary, fontSize: 12),
                      ),
                  ],
                ),
              ),
              if (settings.hasByok)
                Tooltip(
                  message: 'Using your API key',
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Icon(Icons.key_outlined, color: accent, size: 20),
                  ),
                ),
              IconButton(
                tooltip: 'New conversation',
                onPressed: _newChat,
                icon: const Icon(Icons.edit_square, size: 21),
                color: accent,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chatBody(String model, String? conversationId) {
    final colors = context.colors;

    return BlocConsumer<ChatBloc, ChatState>(
      buildWhen: (previous, current) =>
          previous is! ChatLoaded ||
          current is! ChatLoaded ||
          !previous.isStreaming ||
          !current.isStreaming ||
          previous.messages.length != current.messages.length ||
          previous.messages.lastOrNull?.id != current.messages.lastOrNull?.id ||
          previous.isQuotaExceeded != current.isQuotaExceeded ||
          !identical(previous.expandedThinkingMessageIds, current.expandedThinkingMessageIds),
      listener: (context, state) {
        if (state is ChatLoading) _wasLoadingChat = true;
        if (state is! ChatLoaded) return;
        if (((state.isStreaming || _wasStreaming) && !_showScrollToBottom) || _wasLoadingChat) {
          _scrollToBottom();
        }
        if (_wasStreaming && !state.isStreaming) {
          context.read<ConversationBloc>().add(const LoadConversations());
        }
        _wasLoadingChat = false;
        _wasStreaming = state.isStreaming;

        if (state.errorMessage != null && !state.isQuotaExceeded) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.errorMessage!)),
          );
          context.read<ChatBloc>().add(ClearChatError());
        }
      },
      builder: (context, state) {
        final chat = state is ChatLoaded ? state : null;
        final messages = chat?.messages ?? [];
        final isStreaming = chat?.isStreaming ?? false;

        return Column(
          children: [
            if (chat?.isQuotaExceeded == true)
              Material(
                color: colors.surface,
                child: ListTile(
                  leading:
                      Icon(Icons.warning_amber_rounded, color: colors.warning),
                  title: const Text('Shared cloud quota reached.'),
                  trailing: TextButton(
                    onPressed: () => context.push('/settings'),
                    child: const Text('Add API key'),
                  ),
                ),
              ),
            Expanded(
              child: switch (state) {
                ChatLoading() =>
                  const Center(child: CircularProgressIndicator()),
                ChatError() when conversationId != null => Center(
                    child: TextButton.icon(
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Retry loading messages'),
                      onPressed: () => context
                          .read<ChatBloc>()
                          .add(LoadMessages(conversationId)),
                    ),
                  ),
                _ when messages.isEmpty =>
                  ChatWelcome(onPromptTap: _fillPrompt),
                _ => Stack(
                    children: [
                      ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        itemCount: messages.length,
                        itemBuilder: (context, index) {
                          final message = messages[index];
                          Widget bubble(MessageEntity entry) => MessageBubble(
                                message: entry,
                                isThinkingExpanded: chat!.isThinkingExpanded(entry.id),
                                onToggleThinking: () => context
                                    .read<ChatBloc>()
                                    .add(ToggleThinkingExpanded(entry.id)),
                                onRegenerate: conversationId == null
                                    ? null
                                    : () => context.read<ChatBloc>().add(
                                          RegenerateLastResponse(
                                              conversationId: conversationId,
                                              model: model),
                                        ),
                                onViewArtifact: (artifact) =>
                                    ArtifactViewerModal.show(context, artifact),
                                onPromptTap: (prompt) =>
                                    _send(prompt, model, conversationId),
                              );

                          return Center(
                            child: SizedBox(
                              width: 800,
                              child: message.isStreaming
                                  ? BlocSelector<ChatBloc, ChatState, MessageEntity>(
                                      selector: (state) {
                                        final reply = state is ChatLoaded
                                            ? state.messages.lastOrNull
                                            : null;
                                        return reply != null && reply.id == message.id
                                            ? reply
                                            : message;
                                      },
                                      builder: (_, reply) => bubble(reply),
                                    )
                                  : bubble(message),
                            ),
                          );
                        },
                      ),
                      if (_showScrollToBottom)
                        Positioned(
                          bottom: 8,
                          left: 0,
                          right: 0,
                          child: Center(
                            child: IconButton.filledTonal(
                              tooltip: 'Scroll to latest message',
                              onPressed: () => _scrollToBottom(animate: true),
                              icon:
                                  const Icon(Icons.keyboard_arrow_down_rounded),
                            ),
                          ),
                        ),
                    ],
                  ),
              },
            ),
            ChatInputBar(
              controller: _textController,
              focusNode: _composerFocus,
              isStreaming: isStreaming,
              isSubmitting: _isSubmitting || state is ChatLoading,
              onSend: (text) => _send(text, model, conversationId),
              onStop: () => context.read<ChatBloc>().add(StopGeneration()),
              onAttachmentTap: () => context.push('/documents'),
            ),
          ],
        );
      },
    );
  }

  void _fillPrompt(String prompt) {
    HapticUtils.lightImpact();
    _textController.value = TextEditingValue(
      text: prompt,
      selection: TextSelection.collapsed(offset: prompt.length),
    );
  }
}
