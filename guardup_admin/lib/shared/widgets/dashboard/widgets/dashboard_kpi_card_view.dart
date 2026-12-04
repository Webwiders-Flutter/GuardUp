import 'package:flutter/material.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import '../models/dashboard_stats_models.dart';

/// Responsive card grid representing stats as high-contrast enterprise KPI cards.
class DashboardKpiCardView extends StatefulWidget {
  final DashboardChartData chartData;

  const DashboardKpiCardView({super.key, required this.chartData});

  @override
  State<DashboardKpiCardView> createState() => _DashboardKpiCardViewState();
}

class _DashboardKpiCardViewState extends State<DashboardKpiCardView> {
  final ValueNotifier<int?> _hoveredCardNotifier = ValueNotifier<int?>(null);

  @override
  void dispose() {
    _hoveredCardNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.chartData.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.grid_view_rounded,
              size: AppSpacing.xxxl,
              color: context.colors.onSurfaceSecondary.withValues(alpha: 0.35),
            ),
            AppSpacing.sm.h,
            Text(
              'No data recorded for this period',
              style: context.textTheme.bodySmall?.medium().colour(
                context.colors.onSurfaceSecondary,
              ),
            ),
          ],
        ),
      );
    }

    return ValueListenableBuilder<int?>(
      valueListenable: _hoveredCardNotifier,
      builder: (context, hoveredIndex, _) {
        return SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: widget.chartData.items.length,
            // Compact fixed-height tiles that wrap to the available width.
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 220,
              mainAxisExtent: 76,
              crossAxisSpacing: AppSpacing.sm,
              mainAxisSpacing: AppSpacing.sm,
            ),
            itemBuilder: (context, index) {
              final item = widget.chartData.items[index];
              final itemColor = widget.chartData.colorFor(index, context);
              final isHovered = hoveredIndex == index;
              final percent = (widget.chartData.percentageFor(item) / 100)
                  .clamp(0.0, 1.0);

              return MouseRegion(
                cursor: SystemMouseCursors.click,
                onEnter: (_) => _hoveredCardNotifier.value = index,
                onExit: (_) {
                  if (_hoveredCardNotifier.value == index) {
                    _hoveredCardNotifier.value = null;
                  }
                },
                child: InkWell(
                  onTap: item.onTap,
                  borderRadius: AppRadius.mdRadius,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.sm,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: AppRadius.mdRadius,
                      color: isHovered
                          ? itemColor.withValues(alpha: 0.07)
                          : itemColor.withValues(alpha: 0.04),
                      border: Border.all(
                        color: isHovered
                            ? itemColor.withValues(alpha: 0.6)
                            : itemColor.withValues(alpha: 0.18),
                      ),
                    ),
                    child: Row(
                      children: [
                        QuickContainer(
                          px: AppSpacing.sm,
                          py: AppSpacing.sm,
                          radius: AppRadius.sm,
                          color: itemColor.withValues(alpha: 0.14),
                          child: Icon(
                            item.icon ?? Icons.analytics_outlined,
                            size: AppSpacing.md + 2,
                            color: itemColor,
                          ),
                        ),
                        AppSpacing.sm.w,
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Flexible(
                                    child: Text(
                                      widget.chartData.formatValue(
                                        item.value,
                                        compact: true,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: context.textTheme.titleMedium
                                          ?.bold(),
                                    ),
                                  ),
                                  AppSpacing.xs.w,
                                  Text(
                                    widget.chartData.formattedPercentage(item),
                                    style: context.textTheme.labelSmall
                                        ?.semiBold()
                                        .colour(itemColor)
                                        .size(10),
                                  ),
                                ],
                              ),
                              Text(
                                item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.textTheme.bodySmall
                                    ?.medium()
                                    .colour(context.colors.onSurfaceSecondary)
                                    .size(11),
                              ),
                              AppSpacing.xs.h,
                              ClipRRect(
                                borderRadius: AppRadius.fullRadius,
                                child: LinearProgressIndicator(
                                  value: percent,
                                  minHeight: 3,
                                  color: itemColor,
                                  backgroundColor: itemColor.withValues(
                                    alpha: 0.14,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
