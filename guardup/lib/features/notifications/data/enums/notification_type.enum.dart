import 'package:freezed_annotation/freezed_annotation.dart';

import '/gen/assets.gen.dart';

/// Semantic notification type mirroring Postgres `public.notification_type` enum.
enum NotificationType {
  @JsonValue('ACCOUNT_APPROVED')
  accountApproved('ACCOUNT_APPROVED'),

  @JsonValue('ACCOUNT_REJECTED')
  accountRejected('ACCOUNT_REJECTED'),

  @JsonValue('ACCOUNT_BLOCKED')
  accountBlocked('ACCOUNT_BLOCKED'),

  @JsonValue('ACCOUNT_UNBLOCKED')
  accountUnblocked('ACCOUNT_UNBLOCKED'),

  @JsonValue('ACCOUNT_DELETED')
  accountDeleted('ACCOUNT_DELETED'),

  @JsonValue('NEW_USER_REGISTRATION')
  newUserRegistration('NEW_USER_REGISTRATION'),

  @JsonValue('BOOKING_CREATED')
  bookingCreated('BOOKING_CREATED'),

  @JsonValue('BOOKING_CONFIRMED')
  bookingConfirmed('BOOKING_CONFIRMED'),

  @JsonValue('BOOKING_REJECTED')
  bookingRejected('BOOKING_REJECTED'),

  @JsonValue('BOOKING_CANCELLED')
  bookingCancelled('BOOKING_CANCELLED'),

  @JsonValue('BOOKING_LOCATION_REQUESTED')
  bookingLocationRequested('BOOKING_LOCATION_REQUESTED'),

  @JsonValue('BOOKING_LOCATION_APPROVED')
  bookingLocationApproved('BOOKING_LOCATION_APPROVED'),

  @JsonValue('BOOKING_LOCATION_REJECTED')
  bookingLocationRejected('BOOKING_LOCATION_REJECTED'),

  @JsonValue('DOCUMENT_EXPIRY')
  documentExpiry('DOCUMENT_EXPIRY'),

  @JsonValue('MEMBERSHIP_EXPIRY')
  membershipExpiry('MEMBERSHIP_EXPIRY'),

  @JsonValue('DOCUMENT_RESUBMIT_REJECTED')
  documentResubmitRejected('DOCUMENT_RESUBMIT_REJECTED'),

  @JsonValue('PROMOTION_CREATED')
  promotionCreated('PROMOTION_CREATED'),

  @JsonValue('PROMOTION_SUSPENDED')
  promotionSuspended('PROMOTION_SUSPENDED'),

  @JsonValue('PROMOTION_RESTORED')
  promotionRestored('PROMOTION_RESTORED'),

  /// Money moved on the user's account (payment, refund, earnings, fee, ...).
  /// The text says which; `data.reason` and `data.transaction_type` too.
  @JsonValue('TRANSACTION')
  transaction('TRANSACTION'),

  /// A customer reviewed a booking the user took part in. `data.booking_id`.
  @JsonValue('REVIEW')
  review('REVIEW'),

  @JsonValue('SYSTEM')
  system('SYSTEM');

  final String apiValue;

  const NotificationType(this.apiValue);

  /// About a company's advertisement.
  bool get isPromotion => switch (this) {
    promotionCreated || promotionSuspended || promotionRestored => true,
    _ => false,
  };

  /// The SVG icon corresponding to this notification type.
  SvgGenImage get svgIcon {
    switch (this) {
      case NotificationType.accountApproved:
      case NotificationType.accountUnblocked:
      case NotificationType.promotionRestored:
      case NotificationType.promotionCreated:
        return Assets.svg.verified;
      case NotificationType.accountRejected:
      case NotificationType.accountBlocked:
      case NotificationType.accountDeleted:
      case NotificationType.documentExpiry:
      case NotificationType.documentResubmitRejected:
      case NotificationType.promotionSuspended:
        return Assets.svg.profileUpdate;
      case NotificationType.membershipExpiry:
      case NotificationType.review:
        return Assets.svg.badge;
      case NotificationType.transaction:
        return Assets.svg.payout;
      case NotificationType.newUserRegistration:
        return Assets.svg.user;
      case NotificationType.bookingCreated:
        return Assets.svg.calenderPlus;
      case NotificationType.bookingConfirmed:
        return Assets.svg.checked;
      case NotificationType.bookingRejected:
      case NotificationType.bookingCancelled:
        return Assets.svg.calender;
      case NotificationType.bookingLocationRequested:
      case NotificationType.bookingLocationApproved:
      case NotificationType.bookingLocationRejected:
        return Assets.svg.calender;
      case NotificationType.system:
        return Assets.svg.notificationBell;
    }
  }

  /// Filter category mapping: All, Booking, Payment, Account.
  NotificationCategory get category {
    switch (this) {
      case NotificationType.bookingCreated:
      case NotificationType.bookingConfirmed:
      case NotificationType.bookingRejected:
      case NotificationType.bookingCancelled:
      case NotificationType.bookingLocationRequested:
      case NotificationType.bookingLocationApproved:
      case NotificationType.bookingLocationRejected:
      case NotificationType.review:
        return NotificationCategory.booking;
      case NotificationType.membershipExpiry:
      case NotificationType.transaction:
        return NotificationCategory.payment;
      case NotificationType.accountApproved:
      case NotificationType.accountRejected:
      case NotificationType.accountBlocked:
      case NotificationType.accountUnblocked:
      case NotificationType.accountDeleted:
      case NotificationType.newUserRegistration:
      case NotificationType.documentExpiry:
      case NotificationType.documentResubmitRejected:
      case NotificationType.promotionCreated:
      case NotificationType.promotionSuspended:
      case NotificationType.promotionRestored:
      case NotificationType.system:
        return NotificationCategory.account;
    }
  }
}

/// Category tabs for filtering notifications.
enum NotificationCategory {
  @JsonValue('ALL')
  all('ALL'),

  @JsonValue('BOOKING')
  booking('BOOKING'),

  @JsonValue('PAYMENT')
  payment('PAYMENT'),

  @JsonValue('ACCOUNT')
  account('ACCOUNT');

  final String apiValue;

  const NotificationCategory(this.apiValue);

  String get label {
    switch (this) {
      case NotificationCategory.all:
        return 'All';
      case NotificationCategory.booking:
        return 'Booking';
      case NotificationCategory.payment:
        return 'Payment';
      case NotificationCategory.account:
        return 'Account';
    }
  }
}
