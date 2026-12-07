import '/core/constants/api/json_keys.dart';
import '/core/extensions/datetime.extension.dart';
import 'chat_message.model.dart';

/// Body of the `ask-guardup` Edge Function.
class AskRequest {
  const AskRequest({
    required this.message,
    required this.history,
    required this.today,
    this.refine = false,
  });

  final String message;

  /// Earlier messages of this chat, oldest first, so a follow-up makes sense.
  final List<ChatMessage> history;

  /// The admin's local date, for questions such as "today" or "this week".
  final DateTime today;

  /// Skip the ready answers and ask Gemini.
  final bool refine;

  /// The function reads at most this many earlier messages.
  static const maxHistory = 10;

  Map<String, dynamic> toJson() {
    final recent = history.length > maxHistory
        ? history.sublist(history.length - maxHistory)
        : history;
    return {
      JsonKeys.message: message.trim(),
      JsonKeys.history: [
        for (final entry in recent)
          {JsonKeys.role: entry.role.value, JsonKeys.text: _historyText(entry)},
      ],
      JsonKeys.today: today.yyyyMMdd,
      if (refine) JsonKeys.refine: true,
    };
  }

  static const _maxOnScreen = 10;

  /// The message text, plus the records its cards showed, so that "this
  /// company" in a follow-up can be understood.
  static String _historyText(ChatMessage message) {
    final shown = [
      for (final block in message.blocks)
        ...switch (block) {
          AssistantRecordsBlock(:final items) => [
            for (final item in items) (item.title, item.destination),
          ],
          AssistantDetailsBlock(:final title, :final destination) => [
            (title, destination),
          ],
          _ => const <(String, AssistantDestination?)>[],
        },
    ];
    final records = [
      for (final (title, destination) in shown)
        if (destination?.id != null)
          '$title (${destination!.page.name} ${destination.id})',
    ].take(_maxOnScreen);

    return records.isEmpty
        ? message.text
        : '${message.text}\nOn screen: ${records.join('; ')}';
  }
}
