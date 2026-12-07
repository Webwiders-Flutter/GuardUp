import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/error/api_exception.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '../../data/models/ask_request.model.dart';
import '../../data/models/assistant_reply.model.dart';
import '../../data/models/chat_message.model.dart';
import '../../di/ask_guardup.providers.dart';

/// The current conversation, oldest message first. Held in memory only.
class AskGuardUpController extends Notifier<List<ChatMessage>> {
  @override
  List<ChatMessage> build() => const [];

  bool get isReplying => state.any((message) => message.isStreaming);

  /// Starts a new chat. A reply still on its way is dropped.
  void clear() => state = const [];

  /// Asks [prompt]. Ignored when blank or while a reply is on its way.
  Future<void> send(String prompt) async {
    final text = prompt.trim();
    if (text.isEmpty || isReplying) return;

    final request = _request(text, earlier: state);
    final pending = ChatMessage.model();
    state = [...state, ChatMessage.user(text), pending];

    ChatMessage answered;
    try {
      final reply = await _ask(request);
      answered = pending.copyWith(
        text: reply.text,
        blocks: reply.blocks,
        source: reply.source,
        isStreaming: false,
      );
    } on ApiException catch (error) {
      answered = pending.copyWith(error: error.message, isStreaming: false);
    }
    _replace(answered);
  }

  /// Asks Gemini to redo the preset reply [messageId]. The reply is replaced
  /// only by a Gemini answer; otherwise it stays, with the reason added.
  Future<void> refine(String messageId) async {
    if (isReplying) return;
    final index = _indexOfReply(messageId);
    if (index < 1 || state[index].source != AnswerSource.preset) return;

    final original = state[index];
    final request = _request(
      state[index - 1].text,
      earlier: state.sublist(0, index - 1),
      refine: true,
    );
    _replace(original.copyWith(isStreaming: true, refineFailed: false));

    ChatMessage refined;
    try {
      final reply = await _ask(request);
      refined = reply.source == AnswerSource.gemini
          ? original.copyWith(
              text: reply.text,
              blocks: reply.blocks,
              source: reply.source,
              refineFailed: false,
            )
          : original.copyWith(
              blocks: [
                ...original.blocks.where((b) => b is! AssistantNoticeBlock),
                ...reply.blocks.whereType<AssistantNoticeBlock>(),
              ],
              refineFailed: false,
            );
    } on ApiException {
      // Already logged by asyncHandler.
      refined = original.copyWith(refineFailed: true);
    }
    _replace(refined);
  }

  AskRequest _request(
    String message, {
    required List<ChatMessage> earlier,
    bool refine = false,
  }) => AskRequest(
    message: message,
    // A failed exchange has no answer to build on.
    history: earlier.where((entry) => entry.error == null).toList(),
    today: DateTime.now(),
    refine: refine,
  );

  Future<AssistantReply> _ask(AskRequest request) =>
      asyncHandler(() => ref.read(askGuardUpRepositoryProvider).ask(request));

  /// A question and its reply can share an id, so the role is checked too.
  int _indexOfReply(String id) =>
      state.indexWhere((entry) => entry.role.isModel && entry.id == id);

  void _replace(ChatMessage message) {
    // The chat is gone after a sign-out.
    if (!ref.mounted) return;
    final index = _indexOfReply(message.id);
    if (index < 0) return;
    state = [...state]..[index] = message;
  }
}
