import 'package:freezed_annotation/freezed_annotation.dart';

/// What a conversation is about (`public.conversation_reference_type`).
enum ConversationReferenceType {
  @JsonValue('BOOKING')
  booking('BOOKING');

  final String apiValue;

  const ConversationReferenceType(this.apiValue);
}
