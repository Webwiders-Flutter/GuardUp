import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '/features/bookings/data/enums/booking_status.enum.dart';
import '/features/bookings/presentation/screens/bookings_management.screen.dart';
import '/shared/widgets/dashboard/models/dashboard_stats_models.dart';

/// Booking counts per status for the admin dashboard.
class DashboardBookingStats {
  const DashboardBookingStats({this.countByStatus = const {}});

  const DashboardBookingStats.zero() : countByStatus = const {};

  final Map<BookingStatus, int> countByStatus;

  int countForStatus(BookingStatus status) => countByStatus[status] ?? 0;

  int get total => countByStatus.values.fold(0, (sum, count) => sum + count);

  /// One item per booking status. Tapping an item opens the bookings listing
  /// on that status' filter chip.
  DashboardChartData toStatusChartData(BuildContext context) {
    return DashboardChartData(
      title: 'Bookings by Status',
      subtitle: 'Breakdown of bookings across every booking status',
      unitSuffix: ' bookings',
      items: [
        for (final status in BookingStatus.values)
          StatMetricItem(
            id: status.apiValue,
            title: status.label(),
            value: countForStatus(status).toDouble(),
            color: status.color(context),
            icon: status.icon,
            onTap: () =>
                context.push(BookingsManagementScreen.location(status)),
          ),
      ],
    );
  }
}
