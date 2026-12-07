import '/features/ask_guardup/data/models/chat_message.model.dart';

extension ChatMessageX on ChatMessage {
  /// The text without the Markdown marks of a reply, for pasting elsewhere.
  /// A question is returned exactly as typed.
  String get plainText =>
      role.isUser ? text : text.replaceAll('**', '').replaceAll('`', '');
}
