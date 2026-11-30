import 'package:flutter/material.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '/core/extensions/context.extension.dart';

/// Operational lifecycle statuses for GuardUp bookings.
enum BookingStatus {
  @JsonValue('PENDING')
  pending('PENDING', 'Pending'),

  @JsonValue('CONFIRMED')
  confirmed('CONFIRMED', 'Confirmed'),

  @JsonValue('ON_GOING')
  onGoing('ON_GOING', 'Ongoing'),

  @JsonValue('COMPLETED')
  completed('COMPLETED', 'Completed'),

  @JsonValue('CANCELLED')
  cancelled('CANCELLED', 'Cancelled');

  final String apiValue;
  final String label;

  const BookingStatus(this.apiValue, this.label);

  bool get isPending => this == BookingStatus.pending;
  bool get isConfirmed => this == BookingStatus.confirmed;
  bool get isOngoing => this == BookingStatus.onGoing;
  bool get isCompleted => this == BookingStatus.completed;
  bool get isCancelled => this == BookingStatus.cancelled;

  /// URL slug for routing and tab navigation.
  String get slug {
    switch (this) {
      case BookingStatus.pending:
        return 'pending';
      case BookingStatus.confirmed:
        return 'confirmed';
      case BookingStatus.onGoing:
        return 'ongoing';
      case BookingStatus.completed:
        return 'completed';
      case BookingStatus.cancelled:
        return 'cancelled';
    }
  }

  static BookingStatus? tryFromSlug(String? slug) {
    if (slug == null) return null;
    final normalized = slug.trim().toLowerCase();
    for (final status in BookingStatus.values) {
      if (status.slug == normalized ||
          status.apiValue.toLowerCase() == normalized) {
        return status;
      }
    }
    return null;
  }

  static BookingStatus fromApi(String? apiValue) {
    if (apiValue == null) return BookingStatus.pending;
    final normalized = apiValue.trim().toUpperCase();
    for (final status in BookingStatus.values) {
      if (status.apiValue == normalized) return status;
    }
    return BookingStatus.pending;
  }

  IconData get icon {
    switch (this) {
      case BookingStatus.pending:
        return Icons.hourglass_top_rounded;
      case BookingStatus.confirmed:
        return Icons.check_circle_outline_rounded;
      case BookingStatus.onGoing:
        return Icons.radar_rounded;
      case BookingStatus.completed:
        return Icons.task_alt_rounded;
      case BookingStatus.cancelled:
        return Icons.cancel_outlined;
    }
  }

  Color badgeColor(BuildContext context) {
    final colors = context.colors;
    switch (this) {
      case BookingStatus.pending:
        return colors.warning;
      case BookingStatus.confirmed:
        return colors.primary;
      case BookingStatus.onGoing:
        return colors.info;
      case BookingStatus.completed:
        return colors.success;
      case BookingStatus.cancelled:
        return colors.error;
    }
  }

  Color badgeBackgroundColor(BuildContext context) {
    return badgeColor(context).withValues(alpha: 0.12);
  }
}
