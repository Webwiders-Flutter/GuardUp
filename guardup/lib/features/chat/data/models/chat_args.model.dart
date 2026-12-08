import 'package:equatable/equatable.dart';

import 'create_conversation_request.model.dart';

/// Which chat to open: an existing conversation, or the conversation of a
/// reference (created on first use).
class ChatArgs extends Equatable {
  const ChatArgs.conversation(String id) : conversationId = id, request = null;

  const ChatArgs.reference(CreateConversationRequest this.request)
    : conversationId = null;

  final String? conversationId;
  final CreateConversationRequest? request;

  @override
  List<Object?> get props => [conversationId, request];
}
