import 'package:flutter/foundation.dart';

import '../enums/user_report_status.enum.dart';

/// Scopes the reports listing to one booking. Passed as the route `extra` of
/// [UserReportsManagementScreen] from a booking's details.
@immutable
class ReportBookingFilter {
  const ReportBookingFilter({required this.id, required this.bookingNumber});

  /// `bookings.id`.
  final String id;

  /// Shown on the active-filter chip.
  final String bookingNumber;

  @override
  bool operator ==(Object other) =>
      other is ReportBookingFilter &&
      other.id == id &&
      other.bookingNumber == bookingNumber;

  @override
  int get hashCode => Object.hash(id, bookingNumber);
}

/// Key of one reports listing: a status chip (null = all), optionally for one
/// booking.
typedef UserReportListKey = ({
  UserReportStatus? status,
  ReportBookingFilter? booking,
});

/// Everything [UserReportRepository.getPaginated] filters on.
@immutable
class UserReportFilters {
  const UserReportFilters({this.status, this.bookingId, this.search});

  final UserReportStatus? status;
  final String? bookingId;

  /// Matched against both names, the booking number and the description.
  final String? search;
}
