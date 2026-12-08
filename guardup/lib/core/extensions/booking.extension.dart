import 'package:collection/collection.dart';

import '/features/booking/data/models/booking.model.dart';
import '/features/chat/data/enums/conversation_reference_type.enum.dart';
import '/features/chat/data/models/create_conversation_request.model.dart';

extension BookingChatX on BookingModel {
  /// The account that chats for the provider side: the company for a company
  /// booking, otherwise the guard. `null` when it was not loaded.
  String? get providerUserId => companyId != null
      ? company?.userId
      : bodyguards?.map((g) => g.userId).nonNulls.firstOrNull;

  /// Request that opens this booking's chat, or `null` without a provider.
  CreateConversationRequest? get conversationRequest {
    final providerId = providerUserId;
    if (providerId == null) return null;
    return CreateConversationRequest(
      referenceType: ConversationReferenceType.booking,
      referenceId: id,
      customerId: customerId,
      providerId: providerId,
    );
  }
}
