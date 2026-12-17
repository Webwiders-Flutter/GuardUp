import 'package:flutter/material.dart';

import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/booking.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/shared/widgets/feedbacks/widgets/app_sheet.dart';
import '/shared/widgets/sections/wrapper_card.dart';
import '../../data/models/booking_period.model.dart';

typedef BillingEntry = ({String name, double rate});

/// The ⓘ next to the operative rate: opens how the amount is calculated.
class BillingInfoButton extends StatelessWidget {
  const BillingInfoButton({
    super.key,
    required this.period,
    required this.entries,
  });

  final BookingPeriod period;
  final List<BillingEntry> entries;

  @override
  Widget build(BuildContext context) {
    return InkResponse(
      onTap: () => AppSheet.show<void>(
        context: context,
        title: context.l10n.howCalculated,
        action: AppSheetHeaderAction.close,
        child: _Breakdown(period: period, entries: entries),
      ),
      child: Tooltip(
        message: context.l10n.howCalculated,
        child: Padding(
          padding: AppSpacing.xs.allPadding,
          child: Icon(
            Icons.info_outline_rounded,
            size: AppSizes.iconSm,
            color: context.colors.primary,
          ),
        ),
      ),
    );
  }
}

class _Breakdown extends StatelessWidget {
  const _Breakdown({required this.period, required this.entries});

  final BookingPeriod period;
  final List<BillingEntry> entries;

  @override
  Widget build(BuildContext context) {
    final muted = context.textTheme.bodySmall?.colour(
      context.colors.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(period.label(context), style: muted),
        AppSpacing.xs.h,
        Text(
          context.l10n.periodSummary(
            period.dayCount,
            period.dailyHours,
            period.totalHours,
          ),
          style: context.textTheme.titleSmall?.bold().colour(
            context.colors.onSurface,
          ),
        ),
        for (final entry in entries) ...[
          AppSpacing.md.h,
          WrapperCard(
            padding: AppSpacing.md.allPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  entry.name,
                  style: context.textTheme.titleSmall?.bold().colour(
                    context.colors.onSurface,
                  ),
                ),
                AppSpacing.sm.h,
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        context.l10n.hoursTimesRate(
                          period.totalHours,
                          entry.rate.toUsd,
                        ),
                        style: muted,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    AppSpacing.sm.w,
                    Text(
                      (entry.rate * period.totalHours).toUsd,
                      style: context.textTheme.titleSmall?.bold().colour(
                        context.colors.primary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
