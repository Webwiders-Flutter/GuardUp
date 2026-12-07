import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/utils/callback/async_callback.handler.dart';
import '/features/dashboard/data/models/dashboard_promotion_stats.model.dart';
import '/features/dashboard/di/dashboard.providers.dart';
import '/shared/widgets/dashboard/models/dashboard_stats_models.dart';

typedef DashboardPromotionFilterParam = ({
  DateFilterOption option,
  DateTimeRange? customRange,
});

class DashboardPromotionStatsController
    extends AsyncNotifier<DashboardPromotionStats> {
  DashboardPromotionStatsController(this.filterParam);

  final DashboardPromotionFilterParam filterParam;

  @override
  FutureOr<DashboardPromotionStats> build() => _fetchStats();

  Future<DashboardPromotionStats> _fetchStats() {
    return asyncHandler(
      () => ref
          .read(dashboardStatsRepositoryProvider)
          .getPromotionStats(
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
