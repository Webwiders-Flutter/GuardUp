import 'package:flutter/material.dart';

import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/membership_plan.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/shared/widgets/sections/wrapper_card.dart';
import '../../data/models/membership_plan.model.dart';
import '../../data/models/membership_upgrade_quote.model.dart';

/// What buying [plan] costs, shown before the payment sheet opens.
///
/// A new purchase costs the monthly price. For an upgrade ([quote]) it shows
/// the unused days of the current plan taken off, when there are any.
class MembershipPaymentSummary extends StatelessWidget {
  const MembershipPaymentSummary({super.key, required this.plan, this.quote});

  final MembershipPlanModel plan;

  /// Set when this is an upgrade.
  final MembershipUpgradeQuote? quote;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final quote = this.quote;
    final total = quote?.charge ?? plan.pricePerMonth;
    final hasCredit =
        quote != null && quote.remainingDays > 0 && quote.credit > 0;

    return WrapperCard(
      padding: AppSpacing.lg.allPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _row(context, l10n.membershipPlan, plan.name, bold: true),
          if (plan.hasDiscount)
            _row(context, l10n.bookingDiscount, plan.discountLabel(l10n)),
          _row(context, l10n.membershipPlanPrice, plan.pricePerMonth.toUsd),
          if (hasCredit)
            _row(
              context,
              l10n.upgradeCreditRow(quote.remainingDays),
              '-${quote.credit.toUsd}',
              valueColor: context.colors.success,
            ),
          if (quote != null) ...[
            _row(context, l10n.validFrom, quote.newStart.readableDate),
            _row(context, l10n.validUntil, quote.newEnd.readableDate),
          ] else
            _row(context, l10n.validFor, l10n.oneMonth),
          AppSpacing.smd.h,
          Divider(color: context.colors.outline, thickness: 0.4),
          AppSpacing.smd.h,
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(l10n.totalAmount, style: context.textTheme.labelLarge),
              Text(
                total.toUsd,
                style: context.textTheme.headlineSmall?.bold().colour(
                  context.colors.primary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context,
    String label,
    String value, {
    bool bold = false,
    Color? valueColor,
  }) {
    return Padding(
      padding: AppSpacing.md.bPadding,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: context.textTheme.bodyMedium?.colour(
                context.colors.onSurfaceVariant,
              ),
            ),
          ),
          AppSpacing.md.w,
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style:
                  (bold
                          ? context.textTheme.bodyMedium?.bold()
                          : context.textTheme.bodyMedium?.semiBold())
                      ?.colour(valueColor ?? context.colors.onSurface),
            ),
          ),
        ],
      ),
    );
  }
}
