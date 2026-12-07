import 'package:freezed_annotation/freezed_annotation.dart';

import '../enums/answer_source.enum.dart';
import '../enums/chat_role.enum.dart';
import 'assistant_block.model.dart';

export '../enums/answer_source.enum.dart';
export '../enums/chat_role.enum.dart';
export 'assistant_block.model.dart';

part 'chat_message.model.freezed.dart';
part 'chat_message.model.g.dart';

@freezed
sealed class ChatMessage with _$ChatMessage {
  const ChatMessage._();

  const factory ChatMessage({
    required String id,
    required ChatRole role,
    required String text,
    @Default(false) bool isStreaming,
    String? error,
    @Default(<AssistantBlock>[]) List<AssistantBlock> blocks,

    /// Set on a reply; a preset one can be refined with Gemini.
    AnswerSource? source,

    /// Refining could not reach the server; the earlier answer is kept.
    @Default(false) bool refineFailed,
    required DateTime createdAt,
  }) = _ChatMessage;

  factory ChatMessage.fromJson(Map<String, dynamic> json) =>
      _$ChatMessageFromJson(json);

  /// Factory for a user-authored prompt
  factory ChatMessage.user(String text) => ChatMessage(
    id: DateTime.now().microsecondsSinceEpoch.toString(),
    role: ChatRole.user,
    text: text,
    createdAt: DateTime.now(),
  );

  /// Factory for a model response (streaming placeholder)
  factory ChatMessage.model({String text = '', bool isStreaming = true}) =>
      ChatMessage(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        role: ChatRole.model,
        text: text,
        isStreaming: isStreaming,
        createdAt: DateTime.now(),
      );
}
