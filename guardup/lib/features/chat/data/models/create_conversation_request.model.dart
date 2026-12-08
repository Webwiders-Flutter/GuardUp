import 'package:equatable/equatable.dart';

import '/core/constants/api/json_keys.dart';
import '../enums/conversation_reference_type.enum.dart';

/// Request payload for a row in `public.conversations`.
class CreateConversationRequest extends Equatable {
  const CreateConversationRequest({
    required this.referenceType,
    required this.referenceId,
    required this.customerId,
    required this.providerId,
  });

  final ConversationReferenceType referenceType;
  final String referenceId;
  final String customerId;
  final String providerId;

  Map<String, dynamic> toJson() => <String, dynamic>{
    JsonKeys.referenceType: referenceType.apiValue,
    JsonKeys.referenceId: referenceId,
    JsonKeys.customerId: customerId,
    JsonKeys.providerId: providerId,
  };

  @override
  List<Object?> get props => [
    referenceType,
    referenceId,
    customerId,
    providerId,
  ];
}
