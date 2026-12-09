import 'package:collection/collection.dart';

import '/features/booking/data/enums/shared_location_status.enum.dart';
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

/// Booking-level view of the per-guard `booking_location_shares` rows. Rows
/// past their `expires_at` no longer count: they are read-only history.
extension BookingLocationShareX on BookingModel {
  SharedLocationStatus get sharedLocationStatus {
    final now = DateTime.now();
    final active = (locationShares ?? const []).where(
      (share) => share.expiresAt.isAfter(now),
    );
    for (final status in const [
      SharedLocationStatus.approved,
      SharedLocationStatus.pending,
      SharedLocationStatus.rejected,
    ]) {
      if (active.any((share) => share.status == status)) return status;
    }
    return SharedLocationStatus.paused;
  }

  /// Why the last request was rejected; kept until an approval clears it.
  String? get shareLocationReason {
    final now = DateTime.now();
    return (locationShares ?? const [])
        .where((share) => share.expiresAt.isAfter(now))
        .map((share) => share.reason)
        .firstWhere((r) => r != null && r.isNotEmpty, orElse: () => null);
  }
}
