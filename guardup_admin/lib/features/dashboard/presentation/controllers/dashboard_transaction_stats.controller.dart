import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/utils/callback/async_callback.handler.dart';
import '/features/dashboard/data/models/dashboard_transaction_stats.model.dart';
import '/features/dashboard/di/dashboard.providers.dart';
import '/shared/widgets/dashboard/models/dashboard_stats_models.dart';

typedef DashboardTransactionFilterParam = ({
  DateFilterOption option,
  DateTimeRange? customRange,
});

class DashboardTransactionStatsController
    extends AsyncNotifier<DashboardTransactionStats> {
  DashboardTransactionStatsController(this.filterParam);

  final DashboardTransactionFilterParam filterParam;

  @override
  FutureOr<DashboardTransactionStats> build() => _fetchStats();

  Future<DashboardTransactionStats> _fetchStats() {
    return asyncHandler(
      () => ref
          .read(dashboardStatsRepositoryProvider)
          .getTransactionStats(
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
