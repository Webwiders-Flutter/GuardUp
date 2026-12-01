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
  cancelled('CANCELLED');
  cancelled('CANCELLED', 'Cancelled'),

  @JsonValue('REJECTED')
  rejected('REJECTED', 'Rejected');

  final String apiValue;

  const BookingStatus(this.apiValue);

  bool get isPending => this == BookingStatus.pending;
  bool get isConfirmed => this == BookingStatus.confirmed;
  bool get isRejected => this == BookingStatus.rejected;
  bool get isCancelled => this == BookingStatus.cancelled;
  bool get isRejected => this == BookingStatus.rejected;

  String label([AppLocalizations? l10n]) {
    switch (this) {
      case BookingStatus.pending:
        return 'Pending';
      case BookingStatus.confirmed:
        return 'Confirmed';
      case BookingStatus.rejected:
        return 'Rejected';
      case BookingStatus.cancelled:
        return 'cancelled';
      case BookingStatus.rejected:
        return 'rejected';
        return 'Cancelled';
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
      case BookingStatus.rejected:
        return Icons.block_outlined;
    }
  }

  Color color(BuildContext context) {
    final colors = context.colors;
    switch (this) {
      case BookingStatus.pending:
        return colors.warning;
      case BookingStatus.confirmed:
        return colors.primary;
      case BookingStatus.rejected:
      case BookingStatus.cancelled:
        return colors.error;
      case BookingStatus.rejected:
        return colors.error;
    }
  }
}
