import 'package:freezed_annotation/freezed_annotation.dart';

import '../enums/answer_source.enum.dart';
import 'assistant_block.model.dart';

export '../enums/answer_source.enum.dart';

part 'assistant_reply.model.freezed.dart';
part 'assistant_reply.model.g.dart';

/// Answer of the `ask-guardup` Edge Function.
@freezed
sealed class AssistantReply with _$AssistantReply {
  const factory AssistantReply({
    required String text,
    @JsonKey(unknownEnumValue: AnswerSource.fallback)
    @Default(AnswerSource.fallback)
    AnswerSource source,
    @Default(<AssistantBlock>[]) List<AssistantBlock> blocks,
  }) = _AssistantReply;

  factory AssistantReply.fromJson(Map<String, dynamic> json) =>
      _$AssistantReplyFromJson(json);
}
