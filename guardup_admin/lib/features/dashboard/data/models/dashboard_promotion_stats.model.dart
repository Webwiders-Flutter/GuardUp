import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '/features/promotions/data/enums/promotion_phase.enum.dart';
import '/features/promotions/data/enums/promotion_status.enum.dart';
import '/features/promotions/presentation/models/promotion.filter_chips.dart';
import '/features/promotions/presentation/screens/promotions_management.screen.dart';
import '/shared/widgets/dashboard/models/dashboard_stats_models.dart';

/// Ad counts per filter chip of the ads listing, for the admin dashboard.
class DashboardPromotionStats {
  const DashboardPromotionStats({this.countByFilter = const {}});

  const DashboardPromotionStats.zero() : countByFilter = const {};

  final Map<PromotionChipFilter, int> countByFilter;

  int countFor(PromotionChipFilter filter) => countByFilter[filter] ?? 0;

  /// One item per chip except "All". Tapping an item opens the ads listing on
  /// that chip.
  DashboardChartData toStatusChartData(BuildContext context) {
    return DashboardChartData(
      title: 'Advertisements by Status',
      subtitle: 'Breakdown of company advertisements across every status',
      unitSuffix: ' advertisements',
      items: [
        for (final chip in PromotionFilterChips.list())
          if (chip.value case final PromotionChipFilter filter
              when filter != PromotionFilterChips.all)
            StatMetricItem(
              id: chip.label,
              title: chip.label,
              value: countFor(filter).toDouble(),
              color: _phaseOf(filter).color(context),
              icon: _phaseOf(filter).icon,
              onTap: () =>
                  context.push(PromotionsManagementScreen.location(filter)),
            ),
      ],
    );
  }

  /// Lends the chip the color and icon of the ads table's status badge.
  static PromotionPhase _phaseOf(PromotionChipFilter filter) {
    if (filter.expired) return PromotionPhase.expired;
    return switch (filter.status) {
      PromotionStatus.blocked => PromotionPhase.suspended,
      PromotionStatus.deactive => PromotionPhase.off,
      PromotionStatus.active || null => PromotionPhase.live,
    };
  }
}
