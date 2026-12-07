import 'package:freezed_annotation/freezed_annotation.dart';

part 'assistant_config.model.freezed.dart';
part 'assistant_config.model.g.dart';

/// Gemini setup, as `get_assistant_config` returns it. The API key itself is
/// never sent to the app, only its last characters.
@freezed
sealed class AssistantConfig with _$AssistantConfig {
  const factory AssistantConfig({
    @Default(false) bool hasApiKey,
    String? apiKeyHint,
    required String model,
  }) = _AssistantConfig;

  factory AssistantConfig.fromJson(Map<String, dynamic> json) =>
      _$AssistantConfigFromJson(json);
}
