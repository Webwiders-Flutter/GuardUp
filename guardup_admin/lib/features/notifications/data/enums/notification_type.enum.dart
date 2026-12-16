import 'package:flutter/material.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '/core/extensions/context.extension.dart';

/// Mirrors `public.notification_type` in the database.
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

  @JsonValue('PROMOTION_CREATED')
  promotionCreated('PROMOTION_CREATED'),

  @JsonValue('PROMOTION_SUSPENDED')
  promotionSuspended('PROMOTION_SUSPENDED'),

  @JsonValue('PROMOTION_RESTORED')
  promotionRestored('PROMOTION_RESTORED'),

  @JsonValue('TRANSACTION')
  transaction('TRANSACTION'),

  @JsonValue('SYSTEM')
  system('SYSTEM');

  final String apiValue;
  const NotificationType(this.apiValue);

  String get label {
    switch (this) {
      case NotificationType.accountApproved:
        return 'Account Approved';
      case NotificationType.accountRejected:
        return 'Account Rejected';
      case NotificationType.accountBlocked:
        return 'Account Blocked';
      case NotificationType.accountUnblocked:
        return 'Account Unblocked';
      case NotificationType.accountDeleted:
        return 'Account Deleted';
      case NotificationType.newUserRegistration:
        return 'New User Registration';
      case NotificationType.bookingCreated:
        return 'Booking Created';
      case NotificationType.bookingConfirmed:
        return 'Booking Confirmed';
      case NotificationType.bookingRejected:
        return 'Booking Rejected';
      case NotificationType.bookingCancelled:
        return 'Booking Cancelled';
      case NotificationType.promotionCreated:
        return 'Advertisement Created';
      case NotificationType.promotionSuspended:
        return 'Advertisement Suspended';
      case NotificationType.promotionRestored:
        return 'Advertisement Restored';
      case NotificationType.transaction:
        return 'Transaction';
      case NotificationType.system:
        return 'System';
    }
  }

  Color color(BuildContext context) {
    final colors = context.colors;
    switch (this) {
      case NotificationType.accountApproved:
      case NotificationType.accountUnblocked:
      case NotificationType.bookingConfirmed:
      case NotificationType.promotionRestored:
      case NotificationType.promotionCreated:
        return colors.success;
      case NotificationType.accountRejected:
      case NotificationType.accountBlocked:
      case NotificationType.accountDeleted:
      case NotificationType.bookingRejected:
      case NotificationType.promotionSuspended:
        return colors.error;
      case NotificationType.bookingCancelled:
        return colors.warning;
      case NotificationType.newUserRegistration:
      case NotificationType.bookingCreated:
        return colors.info;
      case NotificationType.transaction:
        return colors.success;
      case NotificationType.system:
        return colors.primary;
    }
  }

  IconData get icon {
    switch (this) {
      case NotificationType.accountApproved:
        return Icons.verified_user_rounded;
      case NotificationType.accountRejected:
        return Icons.gpp_bad_rounded;
      case NotificationType.accountBlocked:
        return Icons.block_rounded;
      case NotificationType.accountUnblocked:
        return Icons.lock_open_rounded;
      case NotificationType.accountDeleted:
        return Icons.person_remove_rounded;
      case NotificationType.newUserRegistration:
        return Icons.person_add_alt_1_rounded;
      case NotificationType.bookingCreated:
        return Icons.calendar_today_rounded;
      case NotificationType.bookingConfirmed:
        return Icons.event_available_rounded;
      case NotificationType.bookingRejected:
        return Icons.event_busy_rounded;
      case NotificationType.bookingCancelled:
        return Icons.cancel_outlined;
      case NotificationType.promotionSuspended:
        return Icons.block_rounded;
      case NotificationType.promotionRestored:
      case NotificationType.promotionCreated:
        return Icons.campaign_rounded;
      case NotificationType.transaction:
        return Icons.payments_outlined;
      case NotificationType.system:
        return Icons.notifications_rounded;
    }
  }
}
