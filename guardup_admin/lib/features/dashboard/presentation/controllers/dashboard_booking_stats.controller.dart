import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/utils/callback/async_callback.handler.dart';
import '/features/dashboard/data/models/dashboard_booking_stats.model.dart';
import '/features/dashboard/di/dashboard.providers.dart';
import '/shared/widgets/dashboard/models/dashboard_stats_models.dart';

typedef DashboardBookingFilterParam = ({
  DateFilterOption option,
  DateTimeRange? customRange,
});

class DashboardBookingStatsController
    extends AsyncNotifier<DashboardBookingStats> {
  DashboardBookingStatsController(this.filterParam);

  final DashboardBookingFilterParam filterParam;

  @override
  FutureOr<DashboardBookingStats> build() => _fetchStats();

  Future<DashboardBookingStats> _fetchStats() {
    return asyncHandler(
      () => ref
          .read(dashboardStatsRepositoryProvider)
          .getBookingStats(
            option: filterParam.option,
            customRange: filterParam.customRange,
          ),
    );
  }

  /// Forces a data refresh for the current filter.
  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_fetchStats);
  }
}
