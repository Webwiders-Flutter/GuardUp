import 'dart:async';

import '/app/routes/app_router.dart';
import '/core/constants/api/json_keys.dart';
import '/features/auth/presentation/screens/splash.screen.dart';
import '/features/body_guard/presentation/screens/company_bodyguards.screen.dart';
import '/features/body_guard/presentation/screens/guard_detail.screen.dart';
import '/features/booking/presentation/screens/booking_detail.screen.dart';
import '/features/chat/chat.dart';
import '/features/notifications/bloc/unread_count/unread_notification_count_cubit.dart';
import '/features/notifications/data/enums/notification_type.enum.dart';
import '/features/notifications/presentation/screens/notifications.screen.dart';
import '/features/payments/presentation/screens/membership_plans.screen.dart';
import '/features/promotions/promotions.dart';
import '/core/utils/json_converters/enum.jsonconverter.dart';

/// Opens what a notification is about. Used by the notifications list, the
/// foreground banner and push taps (background / terminated), so every entry
/// point behaves the same. See documentation/notifications_and_user_lifecycle.md,
/// "Opening a notification".
///
/// | Notification                                   | Opens                                   |
/// |------------------------------------------------|-----------------------------------------|
/// | chat message push (`data.conversation_id`)     | that chat                               |
/// | `data.route`                                   | that route                              |
/// | company bodyguard event (`data.bodyguard_id`)  | the bodyguard's details                 |
/// | company bodyguard removed (`BODYGUARD_DELETED`)| the company's bodyguards list           |
/// | own account: approved / rejected / blocked /   | the screen for the account's current    |
/// | unblocked / deleted                            | status (router redirect)                |
/// | ad suspended / restored                        | the company's ads                       |
/// | NEW_USER_REGISTRATION, SYSTEM                  | nothing (push: the notifications list)  |
abstract final class NotificationNavigator {
  /// `data.event` of a company bodyguard removed by an admin.
  static const String _bodyguardDeletedEvent = 'BODYGUARD_DELETED';

  /// Opens the target of a notification from the in-app list. Returns false
  /// when there is nothing to open (the user stays on the list).
  static bool open(NotificationType type, Map<String, dynamic> data) {
    final target = _targetOf(type, data);
    if (target == null) return false;

    final router = AppRouter.router;
    if (target.replace) {
      router.go(target.location);
    } else {
      router.push(target.location, extra: target.extra);
    }
    return true;
  }

  /// Opens a tapped push / foreground banner ([data] is the FCM payload:
  /// `type`, `notification_id` and the notification's data). Marks the
  /// notification read through [unreadCount], then opens its target or the
  /// notifications list.
  static void openPush(
    Map<String, dynamic> data, {
    required UnreadNotificationCountCubit unreadCount,
  }) {
    // Chat pushes have no notification row and no notification type.
    final conversationId = _string(data, JsonKeys.conversationId);
    if (conversationId != null) {
      if (!ActiveChats.contains(conversationId)) {
        AppRouter.router.push(
          ChatScreen.route,
          extra: ChatArgs.conversation(conversationId),
        );
      }
      return;
    }

    final notificationId = _string(data, JsonKeys.notificationId);
    if (notificationId != null) {
      unawaited(unreadCount.markAsRead(notificationId));
    }

    final type =
        NotificationType.values.fromValue(_string(data, JsonKeys.type)) ??
        NotificationType.system;
    if (!open(type, data)) {
      AppRouter.router.push(NotificationsScreen.route);
    }
  }

  static ({String location, Object? extra, bool replace})? _targetOf(
    NotificationType type,
    Map<String, dynamic> data,
  ) {
    final route = _string(data, JsonKeys.route);
    if (route != null) return (location: route, extra: null, replace: false);

    // Company-managed bodyguard events (sent to the company with the
    // ACCOUNT_* types): about the bodyguard, not the company's own account.
    final bodyguardId = _string(data, JsonKeys.bodyguardId);
    if (bodyguardId != null) {
      return _string(data, JsonKeys.event) == _bodyguardDeletedEvent
          ? (
              location: CompanyBodyguardsScreen.route,
              extra: null,
              replace: false,
            )
          : (
              location: GuardDetailScreen.route,
              extra: GuardDetailsArgs(bodyguardId: bodyguardId),
              replace: false,
            );
    }

    switch (type) {
      // The user's own account changed: the router redirect from the splash
      // route lands on the screen for the account's current status (home,
      // approval / rejection, blocked, login after a deletion).
      case NotificationType.accountApproved:
      case NotificationType.accountRejected:
      case NotificationType.accountBlocked:
      case NotificationType.accountUnblocked:
      case NotificationType.accountDeleted:
        return (location: SplashScreen.route, extra: null, replace: true);

      case NotificationType.bookingCreated:
      case NotificationType.bookingConfirmed:
      case NotificationType.bookingRejected:
      case NotificationType.bookingCancelled:
      case NotificationType.bookingLocationRequested:
      case NotificationType.bookingLocationApproved:
      case NotificationType.bookingLocationRejected:
      case NotificationType.review:
        final bookingId = _string(data, JsonKeys.bookingId);
        if (bookingId == null) return null;
        return (
          location: BookingDetailScreen.routeFor(bookingId),
          extra: null,
          replace: false,
        );

      // The company's ads, on the tab where the ad now is.
      case NotificationType.promotionSuspended:
        return (
          location: PromotionsScreen.route,
          extra: PromotionTab.current,
          replace: false,
        );
      case NotificationType.promotionCreated:
      case NotificationType.promotionRestored:
        return (location: PromotionsScreen.route, extra: null, replace: false);

      // The plans screen: renew, or buy a plan again.
      case NotificationType.membershipExpiry:
        return (
          location: MembershipPlansScreen.route,
          extra: null,
          replace: false,
        );

      // A booking payment, refund or earning opens the booking; a membership
      // payment opens the plans. Other money events just show in the list.
      case NotificationType.transaction:
        final bookingId = _string(data, JsonKeys.bookingId);
        if (bookingId != null) {
          return (
            location: BookingDetailScreen.routeFor(bookingId),
            extra: null,
            replace: false,
          );
        }
        if (_string(data, 'reference_type') == 'membership') {
          return (
            location: MembershipPlansScreen.route,
            extra: null,
            replace: false,
          );
        }
        return null;

      // Admin-only, or informational.
      case NotificationType.newUserRegistration:
      case NotificationType.documentExpiry:
      case NotificationType.documentResubmitRejected:
      case NotificationType.system:
        return null;
    }
  }

  static String? _string(Map<String, dynamic> data, String key) {
    final value = data[key]?.toString().trim();
    return value == null || value.isEmpty ? null : value;
  }
}
