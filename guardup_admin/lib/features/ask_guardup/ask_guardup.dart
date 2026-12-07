/// Ask GuardUp: the read-only admin assistant.
///
/// The `ask-guardup` Edge Function answers each question from preset answers,
/// otherwise Gemini, otherwise a default message. Chats live in memory only; a
/// page refresh or sign-out clears them. See documentation/ask_guardup.md.
library;

export 'data/models/assistant_config.model.dart';
export 'di/ask_guardup.providers.dart';
export 'presentation/screens/ask_guardup.screen.dart';
export 'presentation/widgets/ask_guardup_button.widget.dart';
