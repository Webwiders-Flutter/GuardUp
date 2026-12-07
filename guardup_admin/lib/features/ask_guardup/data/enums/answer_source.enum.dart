import 'package:freezed_annotation/freezed_annotation.dart';

/// Where an `ask-guardup` answer came from.
enum AnswerSource {
  /// A ready answer, which the admin can ask Gemini to redo.
  @JsonValue('preset')
  preset,
  @JsonValue('gemini')
  gemini,

  /// No answer; its notice card says why. Also stands for an unknown value.
  @JsonValue('default')
  fallback,
}
