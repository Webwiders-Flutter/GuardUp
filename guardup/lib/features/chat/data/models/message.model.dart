import 'package:freezed_annotation/freezed_annotation.dart';

import '../enums/message_type.enum.dart';

part 'message.model.freezed.dart';
part 'message.model.g.dart';

/// Model mirroring `public.messages`.
@freezed
abstract class MessageModel with _$MessageModel {
  const factory MessageModel({
    required String id,
    required String conversationId,
    required String senderId,
    @JsonKey(unknownEnumValue: MessageType.text)
    @Default(MessageType.text)
    MessageType messageType,
    String? message,
    String? attachmentUrl,

    /// File name the sender picked, for a [MessageType.file] message.
    String? attachmentName,

    /// Point of a [MessageType.location] message; [message] is its address.
    double? latitude,
    double? longitude,
    required DateTime createdAt,
    DateTime? updatedAt,
  }) = _MessageModel;

  factory MessageModel.fromJson(Map<String, dynamic> json) =>
      _$MessageModelFromJson(json);
}
