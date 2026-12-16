import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '/core/constants/api/json_keys.dart';
import '/features/bookings/presentation/screens/bookings_management.screen.dart';
import '/features/bookings/presentation/screens/booking_details.screen.dart';
import '/features/company_bodyguards/presentation/widgets/company_bodyguard_review.panel.dart';
import '/features/promotions/presentation/screens/promotion_details.screen.dart';
import '/features/transactions/presentation/screens/transactions_management.screen.dart';
import '/features/users/presentation/screens/user_details.screen.dart';
import '../data/enums/notification_type.enum.dart';

/// Opens what a notification is about, from its `data` (the same keys travel
/// in the push payload). Works the same for every notification type: admins
/// receive NEW_USER_REGISTRATION (accounts and company bodyguards), BOOKING_*
/// (client bookings & status changes), and any other type carrying these keys
/// opens the same way. See documentation/notifications_and_user_lifecycle.md.
///
/// | data                                   | opens                                |
/// |----------------------------------------|--------------------------------------|
/// | `route`                                | that admin route                     |
/// | `promotion_id`                         | the ad details side panel            |
/// | `booking_id`                           | the booking details side panel       |
/// | `bodyguard_id` (not a deleted one)     | the company bodyguard review panel   |
/// | `user_id`                              | the user's details side panel        |
/// | TRANSACTION with a `booking_id`        | the booking details side panel       |
/// | TRANSACTION otherwise                  | the transactions page                |
/// | booking notification type              | the booking details or bookings page |
/// | nothing of the above (e.g. SYSTEM)     | nothing ([canOpen] is false)         |
abstract final class NotificationNavigator {
  /// `data.event` of a company bodyguard removed by an admin.
  static const String _bodyguardDeletedEvent = 'BODYGUARD_DELETED';

  /// Whether tapping a notification with [data] opens anything.
  static bool canOpen(Map<String, dynamic> data, {NotificationType? type}) =>
      _targetOf(data, type: type) != null;

  /// Opens the target of a notification. [context] must be below a
  /// Navigator (a page, or [AppRouter.rootNavigatorKey]'s context).
  /// Returns false when the notification has nothing to open.
  static bool open(
    BuildContext context,
    Map<String, dynamic> data, {
    NotificationType? type,
  }) {
    final target = _targetOf(data, type: type);
    if (target == null) return false;

    switch (target) {
      case _RouteTarget(:final location):
        context.go(location);
      case _PromotionTarget(:final promotionId):
        PromotionDetailsScreen.show(context: context, promotionId: promotionId);
      case _BookingTarget(:final bookingId):
        BookingDetailsScreen.show(context: context, bookingId: bookingId);
      case _BodyguardTarget(:final bodyguardId):
        CompanyBodyguardReviewPanel.show(
          context: context,
          bodyguardId: bodyguardId,
        );
      case _UserTarget(:final userId):
        UserDetailsScreen.showAsSidebar(context: context, userId: userId);
    }
    return true;
  }

  static _Target? _targetOf(
    Map<String, dynamic> data, {
    NotificationType? type,
  }) {
    final route = _string(data, JsonKeys.route);
    if (route != null) return _RouteTarget(route);

    final promotionId = _string(data, JsonKeys.promotionId);
    if (promotionId != null) return _PromotionTarget(promotionId);

    // Money moved: the booking it was for, else the transactions list.
    if (type == NotificationType.transaction) {
      final transactionBookingId = _string(data, JsonKeys.bookingId);
      return transactionBookingId != null
          ? _BookingTarget(transactionBookingId)
          : const _RouteTarget(TransactionsManagementScreen.route);
    }

    // 1. Direct booking ID (from booking_id or id key)
    final bookingId = _string(data, JsonKeys.bookingId) ?? _string(data, 'id');

    final isBooking =
        type == NotificationType.bookingCreated ||
        type == NotificationType.bookingConfirmed ||
        type == NotificationType.bookingRejected ||
        type == NotificationType.bookingCancelled ||
        _isBookingTypeString(_string(data, JsonKeys.type));

    if (bookingId != null && isBooking) {
      return _BookingTarget(bookingId);
    }

    // 2. Company-managed bodyguard events
    final bodyguardId = _string(data, JsonKeys.bodyguardId);
    if (bodyguardId != null &&
        _string(data, JsonKeys.event) != _bodyguardDeletedEvent) {
      return _BodyguardTarget(bodyguardId);
    }

    // 3. User account events
    final userId = _string(data, JsonKeys.userId);
    if (userId != null) return _UserTarget(userId);

    // 4. Booking ID present even if type wasn't explicitly set
    if (bookingId != null && _string(data, JsonKeys.bookingNumber) != null) {
      return _BookingTarget(bookingId);
    }

    // 5. Booking notification type without discrete booking ID -> navigate to bookings
    if (isBooking) {
      return const _RouteTarget(BookingsManagementScreen.route);
    }

    return null;
  }

  static bool _isBookingTypeString(String? typeStr) {
    if (typeStr == null) return false;
    return typeStr == 'BOOKING_CREATED' ||
        typeStr == 'BOOKING_CONFIRMED' ||
        typeStr == 'BOOKING_REJECTED' ||
        typeStr == 'BOOKING_CANCELLED';
  }

  static String? _string(Map<String, dynamic> data, String key) {
    final value = data[key]?.toString().trim();
    return value == null || value.isEmpty ? null : value;
  }
}

sealed class _Target {
  const _Target();
}

final class _RouteTarget extends _Target {
  const _RouteTarget(this.location);
  final String location;
}

final class _PromotionTarget extends _Target {
  const _PromotionTarget(this.promotionId);
  final String promotionId;
}

final class _BookingTarget extends _Target {
  const _BookingTarget(this.bookingId);
  final String bookingId;
}

final class _BodyguardTarget extends _Target {
  const _BodyguardTarget(this.bodyguardId);
  final String bodyguardId;
}

final class _UserTarget extends _Target {
  const _UserTarget(this.userId);
  final String userId;
}
