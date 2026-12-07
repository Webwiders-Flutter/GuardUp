import 'package:flutter/material.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '/core/extensions/context.extension.dart';
import '/gen/app_localizations.dart';

/// `public.booking_status`. A completed booking is a CONFIRMED booking whose
/// slots have all ended (`is_completed` computed field), not a status.
enum BookingStatus {
  @JsonValue('PENDING')
  pending('PENDING'),

  @JsonValue('CONFIRMED')
  confirmed('CONFIRMED'),

  @JsonValue('REJECTED')
  rejected('REJECTED'),

  @JsonValue('CANCELLED')
  cancelled('CANCELLED'),

  @JsonValue('EXPIRED')
  expired('EXPIRED');

  final String apiValue;

  const BookingStatus(this.apiValue);

  /// Parses a `booking_status` value; null for an unknown or missing one.
  static BookingStatus? fromApi(String? value) {
    final normalized = value?.trim().toUpperCase();
    for (final status in BookingStatus.values) {
      if (status.apiValue == normalized) return status;
    }
    return null;
  }

  bool get isPending => this == BookingStatus.pending;
  bool get isConfirmed => this == BookingStatus.confirmed;
  bool get isRejected => this == BookingStatus.rejected;
  bool get isCancelled => this == BookingStatus.cancelled;
  bool get isExpired => this == BookingStatus.expired;

  String label([AppLocalizations? l10n]) {
    switch (this) {
      case BookingStatus.pending:
        return 'Pending';
      case BookingStatus.confirmed:
        return 'Confirmed';
      case BookingStatus.rejected:
        return 'Rejected';
      case BookingStatus.cancelled:
        return 'Cancelled';
      case BookingStatus.expired:
        return 'Expired';
    }
  }

  IconData get icon {
    switch (this) {
      case BookingStatus.pending:
        return Icons.hourglass_top_rounded;
      case BookingStatus.confirmed:
        return Icons.check_circle_outline_rounded;
      case BookingStatus.rejected:
        return Icons.block_rounded;
      case BookingStatus.cancelled:
        return Icons.cancel_outlined;
      case BookingStatus.expired:
        return Icons.timer_off_outlined;
    }
  }

  Color color(BuildContext context) {
    final colors = context.colors;
    switch (this) {
      case BookingStatus.pending:
        return colors.warning;
      case BookingStatus.confirmed:
        return colors.success;
      case BookingStatus.rejected:
      case BookingStatus.cancelled:
      case BookingStatus.expired:
        return colors.error;
    }
  }
}
