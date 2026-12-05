import 'package:equatable/equatable.dart';

abstract class ChatEvent extends Equatable {
  const ChatEvent();
  @override
  List<Object?> get props => [];
}

class LoadMessages extends ChatEvent {
  final String conversationId;
  const LoadMessages(this.conversationId);
  @override
  List<Object?> get props => [conversationId];
}

class SendMessage extends ChatEvent {
  final String conversationId;
  final String content;
  final String model;
  final String? documentId;

  const SendMessage({
    required this.conversationId,
    required this.content,
    required this.model,
    this.documentId,
  });

  @override
  List<Object?> get props => [conversationId, content, model, documentId];
}

class StopGeneration extends ChatEvent {}

class RegenerateLastResponse extends ChatEvent {
  final String conversationId;
  final String model;
  const RegenerateLastResponse(
      {required this.conversationId, required this.model});
  @override
  List<Object?> get props => [conversationId, model];
}

class ToggleThinkingExpanded extends ChatEvent {
  final String messageId;
  const ToggleThinkingExpanded(this.messageId);
  @override
  List<Object?> get props => [messageId];
}

class ClearChatError extends ChatEvent {}

class ResetChat extends ChatEvent {
  const ResetChat();
}
