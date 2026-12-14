import 'package:collection/collection.dart';
import 'package:flutter/material.dart';

import '/core/extensions/datetime.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/features/booking/data/models/booking_period.model.dart';

import '/features/booking/data/models/booking_slot.model.dart';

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

extension BookingSlotTimesX on BookingSlotModel {
  DateTime get startsAt => DateTime(
    startDate.year,
    startDate.month,
    startDate.day,
    startTime.hour,
    startTime.minute,
  );

  /// On [BookingSlotModel.endDate], the next day for a night shift.
  DateTime get endsAt => DateTime(
    endDate.year,
    endDate.month,
    endDate.day,
    endTime.hour,
    endTime.minute,
  );
}

extension BookingPeriodX on BookingPeriod {
  /// `14 Dec 2026 – 20 Dec 2026, daily 09:00 AM – 05:00 PM`
  String label(BuildContext context) {
    final first = shifts.first;
    final dates = dayCount == 1
        ? startDate.ddMMMMyyyy
        : '${startDate.ddMMMMyyyy} – ${endDate.ddMMMMyyyy}';
    return context.l10n.dailyWindow(
      dates,
      first.start.time12h,
      first.end.time12h,
    );
  }
}
