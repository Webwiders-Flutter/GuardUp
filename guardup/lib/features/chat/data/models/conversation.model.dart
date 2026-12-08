import 'package:freezed_annotation/freezed_annotation.dart';

import '/core/utils/json_converters/embedded.jsonconverter.dart';
import '/features/booking/data/models/booking.model.dart';
import '../enums/conversation_reference_type.enum.dart';
import '../enums/message_type.enum.dart';

part 'conversation.model.freezed.dart';
part 'conversation.model.g.dart';

BookingModel? _bookingFromJson(dynamic json) =>
    EmbeddedParser.parseObject(json, BookingModel.fromJson);

/// Model mirroring `public.conversations` and its computed fields.
@freezed
abstract class ConversationModel with _$ConversationModel {
  const factory ConversationModel({
    required String id,
    @JsonKey(unknownEnumValue: ConversationReferenceType.booking)
    @Default(ConversationReferenceType.booking)
    ConversationReferenceType referenceType,
    required String referenceId,
    required String customerId,
    required String providerId,
    String? lastMessage,
    @JsonKey(unknownEnumValue: MessageType.text) MessageType? lastMessageType,
    String? lastMessageSenderId,
    DateTime? lastMessageAt,
    @Default(0) int customerUnreadCount,
    @Default(0) int providerUnreadCount,
    DateTime? customerLastReadAt,
    DateTime? providerLastReadAt,
    required DateTime createdAt,
    DateTime? updatedAt,

    // Computed fields, present only when selected.
    String? peerName,
    String? peerImageUrl,

    /// Defaults to `true`: a missing value must not allow sending.
    @Default(true) bool isReadOnly,
    @JsonKey(fromJson: _bookingFromJson, includeToJson: false)
    BookingModel? booking,
  }) = _ConversationModel;

  factory ConversationModel.fromJson(Map<String, dynamic> json) =>
      _$ConversationModelFromJson(json);
}
