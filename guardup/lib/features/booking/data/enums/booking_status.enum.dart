import 'package:flutter/material.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '/core/extensions/context.extension.dart';

/// Operational lifecycle statuses for client protection and bodyguard bookings.
enum BookingStatus {
  @JsonValue('PAYMENT_PENDING')
  paymentPending('PAYMENT_PENDING', 'Payment Pending', hasDot: false),

  @JsonValue('PENDING')
  pending('PENDING', 'Pending Confirmation', hasDot: false),

  @JsonValue('CONFIRMED')
  confirmed('CONFIRMED', 'Confirmed', hasDot: true),

  @JsonValue('COMPLETED')
  completed('COMPLETED', 'Completed', hasDot: true),

  @JsonValue('REJECTED')
  rejected('REJECTED', 'Rejected', hasDot: true),

  @JsonValue('CANCELLED')
  cancelled('CANCELLED', 'Cancelled', hasDot: true),

  @JsonValue('EXPIRED')
  expired('EXPIRED', 'Expired', hasDot: true);

  final String apiValue;
  final String label;
  final bool hasDot;

  const BookingStatus(this.apiValue, this.label, {required this.hasDot});

  bool get isPaymentPending => this == BookingStatus.paymentPending;
  bool get isPending => this == BookingStatus.pending;
  bool get isConfirmed => this == BookingStatus.confirmed;
  bool get isCompleted => this == BookingStatus.completed;
  bool get isRejected => this == BookingStatus.rejected;
  bool get isCancelled => this == BookingStatus.cancelled;
  bool get isExpired => this == BookingStatus.expired;

  Color badgeColor(BuildContext context) {
    switch (this) {
      case BookingStatus.paymentPending:
      case BookingStatus.pending:
      case BookingStatus.confirmed:
        return context.colors.primary;
      case BookingStatus.completed:
        return context.colors.success;
      case BookingStatus.rejected:
      case BookingStatus.cancelled:
      case BookingStatus.expired:
        return context.colors.error;
    }
  }

  Color badgeBackgroundColor(BuildContext context) {
    switch (this) {
      case BookingStatus.paymentPending:
      case BookingStatus.pending:
      case BookingStatus.confirmed:
        return context.colors.primary.withValues(alpha: 0.15);
      case BookingStatus.completed:
        return context.colors.success.withValues(alpha: 0.15);
      case BookingStatus.rejected:
      case BookingStatus.cancelled:
      case BookingStatus.expired:
        return context.colors.error.withValues(alpha: 0.15);
    }
  }

  Color badgeBorderColor(BuildContext context) {
    switch (this) {
      case BookingStatus.paymentPending:
      case BookingStatus.pending:
      case BookingStatus.confirmed:
        return context.colors.primary.withValues(alpha: 0.4);
      case BookingStatus.completed:
        return context.colors.success.withValues(alpha: 0.4);
      case BookingStatus.rejected:
      case BookingStatus.cancelled:
      case BookingStatus.expired:
        return context.colors.error.withValues(alpha: 0.4);
    }
  }

  IconData get icon {
    switch (this) {
      case BookingStatus.paymentPending:
        return Icons.payment_rounded;
      case BookingStatus.pending:
        return Icons.hourglass_top_rounded;
      case BookingStatus.confirmed:
        return Icons.check_circle_outline_rounded;
      case BookingStatus.completed:
        return Icons.task_alt_rounded;
      case BookingStatus.rejected:
        return Icons.block_rounded;
      case BookingStatus.cancelled:
        return Icons.cancel_outlined;
      case BookingStatus.expired:
        return Icons.timer_off_outlined;
    }
  }
}
